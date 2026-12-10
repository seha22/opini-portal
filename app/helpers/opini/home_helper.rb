module Opini
  module HomeHelper
    # Kunci fragment cache: kunci rilis Forem + locale aktual (release_adjusted_cache_key
    # tidak memuat I18n.locale) + status login (vary edge: X-Loggedin).
    def opini_cache_key(*parts)
      key = release_adjusted_cache_key(["opini", *parts].join("-")) + "-#{I18n.locale}-#{user_signed_in?}"
      token = Opini::Reactions.cache_token # Fork Opini Portal (F9): agregat nilai ikut flag; kosong bila mati
      key = "#{key}-#{token}" unless token.empty?
      programs = Opini::Programs.cache_token # Fork Opini Portal (F10): topik/kegiatan; kosong bila flag mati
      key = "#{key}-#{programs}" unless programs.empty?
      badge = Opini::WriterBadge.cache_token # Fork Opini Portal (F11): versi lencana di kartu
      key = "#{key}-#{badge}" unless badge.empty?
      # Fork Opini Portal (Sprint 2D): pengaturan hanya memengaruhi navigasi kanal dan sidebar.
      key = "#{key}-#{Opini::Config.cache_token}" if parts.first.in?(%w[channel-bar sidebar])
      Opini::ArticleKinds.enabled? ? "#{key}-article-kinds" : key # Fork Opini Portal (F12)
    end

    # Fork Opini Portal (F8): kunci untuk fragmen yang memuat label/hero kurasi (hero, Diangkat Kembali, feed).
    # Token kosong bila flag mati => kunci persis sama dengan opini_cache_key.
    def opini_curation_cache_key(*parts)
      key = opini_cache_key(*parts)
      token = Opini::Curation.cache_token
      token.empty? ? key : "#{key}-#{token}"
    end

    def opini_feed_path(filter: Opini::Home::DEFAULT_FILTER, page: nil)
      query = {}
      query[:filter] = filter unless filter == Opini::Home::DEFAULT_FILTER
      query[:page] = page if page.to_i > 1
      query.empty? ? root_path : root_path(query)
    end

    # Memuat artikel sesuai urutan ID. Dipanggil DI DALAM blok fragment cache.
    # Tidak ada data per-pengguna (aman untuk fragment cache bersama).
    def opini_load_stories(ids)
      ids = Array(ids)
      return [] if ids.empty?

      articles = Article.where(id: ids).limited_column_select
      # Fork Opini Portal (F12; UX2 menambah opini_unverified untuk label "Belum terverifikasi")
      articles = articles.select(:opini_kind, :opini_unverified) if Opini::ArticleKinds.enabled?
      by_id = articles.index_by(&:id)
      stories = ArticleDecorator.decorate_collection(by_id.values_at(*ids).compact)
      preload_tag_colors(stories) if respond_to?(:preload_tag_colors)
      ActiveRecord::Associations::Preloader.new(
        records: stories.map(&:object), associations: :context_notes, scope: ContextNote.order(:id),
      ).call
      Article.preload_reaction_counts_for_reactable(
        stories.map(&:object).select { |story| story.public_reactions_count.positive? },
      )
      stories
    end

    # Fork Opini Portal (UX3, UX-03a): true bila tag adalah kanal resmi yang belum punya tulisan terbit
    # (hanya saat flag opini_home menyala). Deteksi ber-cache 5 menit; tanpa data per-pengguna.
    # `listing_blank: true` (daftar halaman 1 tanpa filter waktu memang kosong) juga dianggap kosong, supaya kanal
    # yang hanya berisi tulisan di luar jendela/skor feed tidak menampilkan area kosong.
    def opini_channel_empty?(tag, listing_blank: false)
      return false unless Opini::Home.enabled? && tag && Opini::Channels.tag_ids.include?(tag.id)

      listing_blank || Opini::Home::Queries.channel_empty?(tag)
    end

    # Fork Opini Portal (UX4, T-07): halaman /t/<kanal> memakai kartu editorial + tautan halaman berikutnya
    # (bukan kartu feed forum + infinite scroll JS) untuk kanal resmi, di balik flag :opini_home.
    def opini_channel_cards?(tag)
      Opini::Home.enabled? && Opini::Channels.official?(tag)
    end

    # Tautan "Lihat tulisan lainnya". Dengan filter waktu: path filter + ?page=N (param `page` lolos filter Fastly).
    def opini_channel_next_path(tag, page:)
      timeframe = params[:timeframe].to_s
      base = tag_path(tag.name)
      # Tanpa filter waktu: bentuk kanonik /t/<kanal>/page/N (sama dengan canonical dan sidebar).
      return "#{base}/page/#{page}" if timeframe.blank?

      base = "#{base}/#{timeframe}" if timeframe == Timeframe::LATEST_TIMEFRAME
      base = "#{base}/top/#{timeframe}" if Timeframe::FILTER_TIMEFRAMES.include?(timeframe)
      "#{base}?page=#{page}"
    end

    # Kanal resmi pertama pada tag artikel -> { slug:, name: } atau nil.
    def opini_channel_badge(article, tags_by_name)
      slug = Opini::Channels.channel_for(article)
      return if slug.blank?

      tag = tags_by_name[slug]
      { slug: slug, name: tag&.pretty_name.presence || slug, bg: tag&.bg_color_hex, fg: tag&.text_color_hex }
    end
  end
end
