module Opini
  # Halaman profil penulis (F4). Toggle lewat Feature Flag :opini_profile
  # (admin > Feature Flags); default mati => profil bawaan Forem utuh.
  # Catatan: sengaja bukan `Opini::Profile` agar tidak menutupi konstanta ::Profile.
  module AuthorProfile
    FLAG = :opini_profile
    # Parameter `filter` dipakai (bukan `tab`) karena `filter` masuk daftar aman Fastly
    # (config/fastly/snippets/safe_params_list.vcl); `tab` akan dibuang di edge.
    TABS = %w[terbit pilihan tentang].freeze
    DEFAULT_TAB = "terbit".freeze
    LIST_TABS = %w[terbit pilihan].freeze
    PER_PAGE = 12
    MAX_PAGE = 50
    LIST_TTL = 90.seconds
    STATS_TTL = 10.minutes

    def self.enabled?
      FeatureFlag.enabled?(FLAG)
    end

    def self.normalize_tab(value)
      value = value.to_s
      TABS.include?(value) ? value : DEFAULT_TAB
    end

    def self.normalize_page(value)
      value.to_i.clamp(1, MAX_PAGE)
    end

    def self.published_scope(user)
      Article.published.from_subforem.full_posts.where(user_id: user.id)
    end

    # Statistik ringkas: { articles:, followers:, reactions: }. Pengikut memakai cache bawaan
    # User#good_standing_followers_count; artikel & apresiasi (jumlah reaksi publik yang diterima
    # semua tulisan terbit) disimpan di Rails.cache sebagai angka saja.
    def self.stats(user)
      totals = Rails.cache.fetch(cache_key("stats", user.id), expires_in: STATS_TTL) do
        scope = published_scope(user)
        { articles: scope.count, reactions: scope.sum(:public_reactions_count) }
      end
      totals.merge(followers: user.good_standing_followers_count)
    end

    # ID tulisan untuk satu halaman tab daftar: { ids: [...], has_next: bool }.
    # PER_PAGE + 1 ID diambil agar has_next diketahui tanpa COUNT.
    def self.article_ids(user, tab:, page: 1)
      tab = LIST_TABS.include?(tab.to_s) ? tab.to_s : DEFAULT_TAB
      page = normalize_page(page)
      Rails.cache.fetch(cache_key("list", user.id, tab, page), expires_in: LIST_TTL) do
        scope = published_scope(user)
        scope = scope.featured if tab == "pilihan"
        ids = scope.order(published_at: :desc, id: :desc).offset((page - 1) * PER_PAGE).limit(PER_PAGE + 1).ids
        { ids: ids.first(PER_PAGE), has_next: ids.size > PER_PAGE }
      end
    end

    def self.cache_key(*parts)
      ["opini-profile-v1", I18n.locale, RequestStore.store[:subforem_id], *parts].join("/")
    end
    private_class_method :cache_key
  end
end
