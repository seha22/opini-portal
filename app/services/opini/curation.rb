module Opini
  # Fork Opini Portal (F8): kurasi terlihat. Tiga label:
  #   Pilihan          = Article#featured bawaan Forem (semantik tidak diubah)
  #   Artikel Utama    = headline beranda; hanya dari Pilihan, maksimal HEADLINE_SLOTS aktif
  #   Diangkat Kembali = tulisan lawas (>= RESURFACE_MIN_AGE) yang diangkat lagi; tidak mengubah published_at
  # Flag :opini_curation (mati secara bawaan). Hanya staf (admin, super_admin, super moderator) yang boleh
  # mengubah, karena slot bersifat situs. Flag mati = perilaku dan tampilan persis seperti sebelumnya.
  module Curation
    FLAG = :opini_curation
    HEADLINE_SLOTS = 5
    RESURFACE_MIN_AGE = 30.days
    RESURFACE_DISPLAY = 4
    KINDS = %w[pilihan utama diangkat].freeze
    ACTIONS = { "pilihan" => %i[feature! unfeature!], "utama" => %i[headline! unheadline!],
                "diangkat" => %i[resurface! unresurface!] }.freeze
    LOCK_KEY = 8_201_209 # kunci advisory transaksi: serialisasi perubahan slot
    VERSION_KEY = "opini-curation-version".freeze

    Result = Struct.new(:success, :code, :message, keyword_init: true) do
      def success?
        success
      end

      def self.ok(code)
        new(success: true, code: code, message: I18n.t("opini.curation.flash.#{code}"))
      end

      def self.failure(code, **opts)
        new(success: false, code: code, message: I18n.t("opini.curation.errors.#{code}", **opts))
      end
    end

    module_function

    def enabled?
      FeatureFlag.enabled?(FLAG)
    end

    # Hanya staf; peran dibaca langsung dari DB (pola Opini::Review).
    def staff?(user)
      Opini::Review.staff?(user)
    end

    # Token pendek untuk kunci fragment cache; kosong bila flag mati (kunci lama tetap persis sama).
    def cache_token
      return "" unless enabled?

      "c#{Rails.cache.fetch(VERSION_KEY) { SecureRandom.hex(3) }}"
    end

    def bump_version!
      Rails.cache.write(VERSION_KEY, SecureRandom.hex(3))
    end

    def curation_for(article)
      Opini::ArticleCuration.find_by(article_id: article.id)
    end

    def headline?(article)
      article.featured? && curation_for(article)&.headline_at.present?
    end

    def resurfaced?(article)
      curation_for(article)&.resurfaced_at.present?
    end

    # { article_id => [:headline | :featured, :resurfaced] } dengan satu query untuk seluruh daftar.
    # Kosong bila flag mati (kartu tanpa badge baru).
    def labels_for(articles)
      return {} unless enabled?

      articles = Array(articles)
      return {} if articles.empty?

      # Satu query: featured dibaca dari DB (kolom itu tidak ada di Article.limited_column_select).
      rows = Article.where(id: articles.map(&:id))
        .joins("LEFT JOIN opini_article_curations ON opini_article_curations.article_id = articles.id")
        .pluck("articles.id", "articles.featured", "opini_article_curations.headline_at",
               "opini_article_curations.resurfaced_at")
        .to_h { |id, featured, head, res| [id, labels_for_row(featured, head, res)] }
      articles.to_h { |article| [article.id, rows.fetch(article.id, [])] }
    end

    def labels_for_row(featured, headline_at, resurfaced_at)
      labels = []
      labels << (headline_at ? :headline : :featured) if featured
      labels << :resurfaced if resurfaced_at
      labels
    end

    def headline_ids(limit: HEADLINE_SLOTS)
      Opini::ArticleCuration.active_headlines.limit(limit).pluck(:article_id)
    end

    def resurfaced_ids(limit: RESURFACE_DISPLAY)
      Opini::ArticleCuration.active_resurfaced.limit(limit).pluck(:article_id)
    end

    # Menjalankan aksi untuk jenis URL (pilihan|utama|diangkat); remove = cabut.
    def perform(kind, remove, user, article)
      public_send(ACTIONS.fetch(kind.to_s)[remove ? 1 : 0], user, article)
    end

    def feature!(user, article)
      guard(user, article) do
        next Result.failure(:already_featured) if article.featured?

        set_featured(article, true)
        Result.ok(:featured)
      end
    end

    def unfeature!(user, article)
      guard(user, article) do
        next Result.failure(:not_featured) unless article.featured?

        set_featured(article, false)
        curation = curation_for(article)
        curation.update!(headline_at: nil, headline_by: nil) if curation&.headline_at
        Result.ok(:unfeatured)
      end
    end

    def headline!(user, article)
      guard(user, article) do
        next Result.failure(:already_headline) if headline?(article)

        set_featured(article, true) unless article.featured?
        curation = Opini::ArticleCuration.find_or_initialize_by(article_id: article.id)
        curation.update!(headline_at: Time.current, headline_by: user)
        demote_overflow!(user)
        Result.ok(:headlined)
      end
    end

    def unheadline!(user, article)
      guard(user, article) do
        curation = curation_for(article)
        next Result.failure(:not_headline) unless curation&.headline_at

        curation.update!(headline_at: nil, headline_by: nil)
        Result.ok(:unheadlined)
      end
    end

    def resurface!(user, article)
      guard(user, article) do
        next Result.failure(:already_resurfaced) if resurfaced?(article)
        if article.published_at > RESURFACE_MIN_AGE.ago
          next Result.failure(:too_recent, days: RESURFACE_MIN_AGE.in_days.to_i)
        end

        curation = Opini::ArticleCuration.find_or_initialize_by(article_id: article.id)
        curation.update!(resurfaced_at: Time.current, resurfaced_by: user)
        Result.ok(:resurfaced)
      end
    end

    def unresurface!(user, article)
      guard(user, article) do
        curation = curation_for(article)
        next Result.failure(:not_resurfaced) unless curation&.resurfaced_at

        curation.update!(resurfaced_at: nil, resurfaced_by: nil)
        Result.ok(:unresurfaced)
      end
    end

    # Satu pembungkus untuk semua aksi: flag, peran, artikel terbit, kunci advisory, purge cache.
    def guard(user, article)
      return Result.failure(:disabled) unless enabled?
      return Result.failure(:forbidden) unless staff?(user)
      return Result.failure(:not_published) unless publishable?(article)

      result = nil
      ActiveRecord::Base.transaction do
        ActiveRecord::Base.connection.execute("SELECT pg_advisory_xact_lock(#{LOCK_KEY})")
        article.reload
        # Dicek ulang setelah lock: artikel bisa saja di-unpublish di antara cek awal dan lock.
        result = publishable?(article) ? yield : Result.failure(:not_published)
      end
      after_change(user, article, result) if result.success?
      result
    end

    def publishable?(article)
      article.present? && article.persisted? && article.published? && article.published_at.present? &&
        !article.scheduled?
    end

    # Beranda di-cache di edge (kunci pengganti "main_app_home_page" / "opini-home"); versi fragment saja
    # tidak cukup. Dipanggil juga saat flag dinyalakan/dimatikan.
    def refresh_caches!
      bump_version!
      EdgeCache::PurgeByKey.call(%w[main_app_home_page opini-home], fallback_paths: ["/"]) unless Rails.env.development?
    end

    # Baris Utama yang artikelnya sudah bukan Pilihan (dicabut lewat Admin Forem) dibersihkan supaya tidak
    # muncul lagi bila artikel itu kelak dijadikan Pilihan kembali. Idempoten; dipanggil saat hero dihitung ulang.
    def clear_stale_headlines!
      stale = Opini::ArticleCuration.where.not(headline_at: nil)
        .where(article_id: Article.where(featured: false).select(:id))
      stale.update_all(headline_at: nil, headline_by_id: nil, updated_at: Time.current)
    end

    def after_change(user, article, result)
      refresh_caches!
      article.purge
      Rails.logger.info("[opini:curation] #{result.code} article=#{article.id} by=#{user.id}")
    end

    # Pilihan tetap bawaan Forem; update_columns menghindari callback/validasi artikel lawas
    # (validasi kanal F4, gerbang tinjauan F7). Cache edge dibersihkan di after_change.
    def set_featured(article, value)
      article.update_columns(featured: value, updated_at: Time.current)
    end

    # Utama aktif melebihi HEADLINE_SLOTS: yang tertua turun (tetap Pilihan). Dicatat di log.
    def demote_overflow!(user)
      Opini::ArticleCuration.active_headlines.offset(HEADLINE_SLOTS).to_a.each do |old|
        old.update!(headline_at: nil, headline_by: nil)
        Rails.logger.info("[opini:curation] demoted article=#{old.article_id} by=#{user.id} (slot penuh)")
      end
    end

    def flag_line
      state = if enabled?
                "nyala"
              else
                FeatureFlag.exist?(FLAG) ? "mati" : "mati (belum dibuat)"
              end
      "flag #{FLAG}: #{state}"
    end

    def status_lines
      [flag_line,
       "artikel utama aktif: #{Opini::ArticleCuration.active_headlines.count} (maks #{HEADLINE_SLOTS})",
       "diangkat kembali aktif: #{Opini::ArticleCuration.active_resurfaced.count} (tampil maks #{RESURFACE_DISPLAY})"]
    end
  end
end
