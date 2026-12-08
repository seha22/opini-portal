module Opini
  # Fork Opini Portal (F9): reaksi bermakna berbahasa Indonesia + widget "Nilai Tertinggi".
  # Slug reaksi (config/reactions.yml) TIDAK berubah; hanya label tampilan yang diganti, dan hanya saat flag
  # :opini_reactions menyala. Flag mati = label bawaan Forem persis dan widget tidak tampil.
  module Reactions
    FLAG = :opini_reactions
    # slug => kunci i18n label (opini.reactions.labels.<kunci>)
    LABEL_KEYS = { like: :like, unicorn: :unicorn, exploding_head: :exploding_head,
                   raised_hands: :raised_hands, fire: :fire }.freeze
    TOP_RATED_LIMIT = 5
    TOP_RATED_WINDOW = 24.hours # jendela pemberian nilai; Kompasiana memakai 12 jam, situs kecil butuh lebih longgar
    TOP_RATED_ARTICLE_AGE = 7.days # hanya artikel yang terbit dalam rentang ini
    TOP_RATED_MIN = 1
    TOP_RATED_TTL = 10.minutes
    CACHE_VERSION = "opini-reactions-v1".freeze

    module_function

    def enabled?
      FeatureFlag.enabled?(FLAG)
    end

    # Label tampilan untuk slug; nil bila flag mati atau slug tidak dipetakan (pemanggil memakai nama bawaan).
    def display_name(slug)
      return unless enabled?

      key = LABEL_KEYS[slug.to_s.to_sym]
      key && I18n.t("opini.reactions.labels.#{key}")
    end

    # Token kunci fragment cache; kosong bila flag mati (kunci lama tetap persis sama).
    def cache_token
      enabled? ? "r1-#{I18n.locale}" : ""
    end

    # Kategori publik yang dihitung sebagai "nilai": tanpa readinglist (published: false) dan tanpa privileged.
    def public_slugs
      ReactionCategory.public.map(&:to_s)
    end

    # [article_id, ...] urut jumlah nilai publik terbanyak yang diberikan dalam TOP_RATED_WINDOW.
    # Satu query agregat; hanya ID yang di-cache. [] bila flag mati.
    def top_rated_ids(limit: TOP_RATED_LIMIT)
      return [] unless enabled?

      Rails.cache.fetch([CACHE_VERSION, "top-rated", limit, RequestStore.store[:subforem_id]],
                        expires_in: TOP_RATED_TTL) do
        compute_top_rated_ids(limit)
      end
    end

    def compute_top_rated_ids(limit)
      articles = Article.published.from_subforem
        .where("articles.score > ?", Articles::Feeds::Latest::MINIMUM_SCORE)
        .where(published_at: TOP_RATED_ARTICLE_AGE.ago..Time.current) # bukan terjadwal
      Reaction.where(reactable_type: "Article", category: public_slugs, created_at: TOP_RATED_WINDOW.ago..)
        .where(status: %w[valid confirmed])
        .where(reactable_id: articles.select(:id))
        .group(:reactable_id)
        .having("COUNT(*) >= ?", TOP_RATED_MIN)
        .order(Arel.sql("COUNT(*) DESC, reactable_id DESC"))
        .limit(limit)
        .pluck(:reactable_id)
    end
    private_class_method :compute_top_rated_ids

    def flag_line
      state = if enabled?
                "nyala"
              else
                FeatureFlag.exist?(FLAG) ? "mati" : "mati (belum dibuat)"
              end
      "flag #{FLAG}: #{state}"
    end

    def status_lines
      labels = LABEL_KEYS.keys.map { |slug| "#{slug}=#{I18n.t("opini.reactions.labels.#{slug}")}" }.join(", ")
      [flag_line, "label: #{labels}",
       "Nilai Tertinggi: maks #{TOP_RATED_LIMIT} artikel, jendela #{TOP_RATED_WINDOW.in_hours.to_i} jam, " \
       "artikel terbit <= #{TOP_RATED_ARTICLE_AGE.in_days.to_i} hari, cache #{TOP_RATED_TTL.in_minutes.to_i} menit"]
    end

    # Hanya beranda yang di-purge dari edge (halaman artikel mengikuti TTL edge). Cache ID top-rated tidak perlu
    # dihapus: ia hanya dibaca saat flag nyala dan fragmen sidebar berganti kunci lewat cache_token.
    def refresh_caches!
      EdgeCache::PurgeByKey.call(%w[main_app_home_page opini-home], fallback_paths: ["/"]) unless Rails.env.development?
    end
  end
end
