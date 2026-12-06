module Opini
  # Konstanta & helper kecil untuk beranda editorial (F2).
  # Toggle lewat Feature Flag :opini_home (admin > Feature Flags); default mati.
  module Home
    FLAG = :opini_home
    FILTERS = %w[terbaru terpopuler pilihan].freeze
    DEFAULT_FILTER = "terbaru".freeze
    MAX_PAGE = 20
    PER_PAGE = Article::DEFAULT_FEED_PAGINATION_WINDOW_SIZE

    def self.enabled?
      FeatureFlag.enabled?(FLAG)
    end

    def self.normalize_filter(value)
      value = value.to_s
      FILTERS.include?(value) ? value : DEFAULT_FILTER
    end

    def self.normalize_page(value)
      value.to_i.clamp(1, MAX_PAGE)
    end

    # Kunci cache lintas-locale & subforem untuk Rails.cache (nilai = ID / tuple kecil).
    def self.cache_key(*parts, locale: I18n.locale, subforem_id: RequestStore.store[:subforem_id])
      ["opini-home-v1", locale, subforem_id, *parts].join("/")
    end
  end
end
