module Opini
  # Menerapkan konfigurasi F1 Opini Portal ke DB hanya lewat model bawaan Forem
  # (Settings::*, Tag, NavigationLink, Page). Idempoten: aman dijalankan berulang.
  #
  # Logo TIDAK diatur di sini; unggah lewat Admin > Customization > Config.
  class Setup
    MANAGED_MARKER = "<!-- opini:managed -->".freeze
    DRAFT_BANNER = "> **DRAFT — menunggu review pemilik portal. Bukan teks hukum final.**".freeze
    DEFAULT_NAME = "Opini Portal".freeze
    DEFAULT_TAGLINE = "Ruang opini dan jurnalisme warga".freeze
    DEFAULT_DESCRIPTION = "Portal opini dan jurnalisme warga: tempat warga menulis analisis, " \
                          "sudut pandang, dan kisah dari berbagai kanal.".freeze
    DEFAULT_COLOR = "#1d4ed8".freeze

    # name = nama tampilan (Tag#pretty_name + label Navigation Link); icon = berkas twemoji bawaan.
    CHANNELS = [
      { slug: "opini", name: "Opini", bg: "#1d4ed8", text: "#ffffff", icon: "thinking",
        summary: "Analisis, sudut pandang, dan argumen kritis atas isu terkini." },
      { slug: "nasional", name: "Nasional & Publik", bg: "#b91c1c", text: "#ffffff", icon: "flag",
        summary: "Kebijakan publik, isu sosial-politik, dan dinamika masyarakat luas." },
      { slug: "ekonomi", name: "Ekonomi & Bisnis", bg: "#047857", text: "#ffffff", icon: "shopping",
        summary: "UMKM, keuangan pribadi, tren pasar, dan dunia kerja." },
      { slug: "teknologi", name: "Teknologi & Digital", bg: "#6d28d9", text: "#ffffff", icon: "rocket",
        summary: "AI, media sosial, keamanan digital, gadget, dan budaya internet." },
      { slug: "humaniora", name: "Humaniora & Sosial", bg: "#b45309", text: "#ffffff", icon: "hands",
        summary: "Keseharian, relasi sosial, pendidikan, bahasa, dan nilai kehidupan." },
      { slug: "budaya", name: "Budaya & Gaya Hidup", bg: "#be185d", text: "#ffffff", icon: "sparkle-heart",
        summary: "Seni, tradisi lokal, kuliner, hobi, dan refleksi gaya hidup." },
      { slug: "kesehatan", name: "Kesehatan & Wellness", bg: "#0f766e", text: "#ffffff", icon: "heart",
        summary: "Pengalaman perawatan, kesehatan mental, kebugaran, dan edukasi awam." },
      { slug: "perjalanan", name: "Kisah & Perjalanan", bg: "#0369a1", text: "#ffffff", icon: "look",
        summary: "Catatan perjalanan (travelogue), merantau, dan cerita pengalaman personal." },
      { slug: "hiburan", name: "Hiburan & Komunitas", bg: "#c2410c", text: "#ffffff", icon: "tada",
        summary: "Ulasan film/musik/buku, pop culture, serta cerita komunitas." },
    ].freeze

    NAV_START = 11

    # Tautan bawaan upstream berbahasa Inggris (dibuat `navigation_links:create`) dan penanganannya.
    # :rename = ganti nama ke label fork (dihapus bila label fork sudah ada); :delete = duplikat tautan fork.
    LOCALIZED_NAV_LINKS = [
      { name: "Terms of Use", url: "/terms", action: :rename, to: "Ketentuan Penggunaan" },
      { name: "Code of Conduct", url: "/code-of-conduct", action: :rename, to: "Pedoman Komunitas & Komentar" },
      { name: "Privacy Policy", url: "/privacy", action: :rename, to: "Kebijakan Privasi" },
      { name: "Contact", url: "/contact", action: :delete },
      { name: "Home", url: "/", action: :rename, to: "Beranda" },
      { name: "Reading List", url: "/readinglist", action: :rename, to: "Daftar Bacaan" },
    ].freeze

    # key = slug Page (route bawaan Forem memakai slug ini); nav = label tautan footer (section other)
    PAGES = {
      "about" => { title: "Tentang Portal", icon: "smart" },
      "code-of-conduct" => { title: "Pedoman Komunitas & Komentar", icon: "thumb-up" },
      "terms" => { title: "Ketentuan Penggunaan", icon: "look" },
      "privacy" => { title: "Kebijakan Privasi", icon: "suspicious" },
      "contact" => { title: "Kontak Pengaduan", icon: "contact" }
    }.freeze

    def self.call(io: $stdout)
      new(io: io).call
    end

    def initialize(io: $stdout)
      @io = io
    end

    def call
      setup_branding
      setup_locale
      setup_tags
      setup_navigation_links
      localize_default_navigation_links
      setup_pages
      setup_home_flag
      bust_caches
      true
    end

    private

    attr_reader :io

    def say(message)
      io.puts("[opini:setup] #{message}")
    end

    # ENV OPINI_* hanyalah *seed*: nilai ditulis hanya bila setelan belum dikustomisasi admin
    # (kosong, bawaan Forem, atau placeholder fork). Paksa timpa dengan OPINI_FORCE_BRANDING=true.
    def apply_setting(klass, name, env_key, fallback)
      current = klass.public_send(name)
      return unless force_branding? || placeholder?(klass, name, current, fallback)

      value = ENV[env_key].presence || fallback
      klass.public_send(:"#{name}=", value) if current != value
    rescue ActiveRecord::RecordInvalid => e
      say "GAGAL set #{klass}.#{name}: #{e.message}"
    end

    def force_branding?
      ENV["OPINI_FORCE_BRANDING"] == "true"
    end

    def placeholder?(klass, name, current, fallback)
      current.blank? || current == klass.get_default(name) || current == fallback
    end

    def setup_branding
      apply_setting(Settings::Community, :community_name, "OPINI_COMMUNITY_NAME", DEFAULT_NAME)
      apply_setting(Settings::Community, :tagline, "OPINI_TAGLINE", DEFAULT_TAGLINE)
      apply_setting(Settings::Community, :community_description, "OPINI_DESCRIPTION", DEFAULT_DESCRIPTION)
      apply_setting(Settings::Community, :member_label, "OPINI_MEMBER_LABEL", "penulis")
      apply_setting(Settings::UserExperience, :primary_brand_color_hex, "OPINI_PRIMARY_COLOR", DEFAULT_COLOR)
      say "branding diterapkan (logo diunggah admin lewat Settings)"
    end

    def setup_locale
      if Constants::Settings::UserExperience::SUPPORTED_LOCALES.key?("id")
        Settings::UserExperience.default_locale = "id" unless Settings::UserExperience.default_locale == "id"
        say "default_locale = id"
      else
        say "LEWATI default_locale: locale 'id' belum ada di SUPPORTED_LOCALES (diterapkan otomatis saat tersedia)"
      end

      if Languages::Detection.codes.include?("id")
        Settings::General.default_content_language = "id" unless Settings::General.default_content_language == "id"
      else
        say "LEWATI default_content_language: 'id' tidak didukung"
      end
    end

    def setup_tags
      CHANNELS.each do |channel|
        tag = Tag.find_or_initialize_by(name: channel[:slug])
        tag.assign_attributes(
          supported: true, pretty_name: channel[:name], short_summary: channel[:summary],
          bg_color_hex: channel[:bg], text_color_hex: channel[:text]
        )
        if tag.rules_markdown.blank?
          tag.rules_markdown = "Tulis sesuai fokus kanal **#{channel[:name]}**: #{channel[:summary]}"
        end
        tag.save!
      end
      say "#{CHANNELS.size} tag kanal diterapkan"
    end

    def nav_icon(icon_name)
      Rails.root.join("app/assets/images/twemoji/#{icon_name}.svg").read.strip
    end

    def upsert_nav(name:, url:, icon:, position:, section:)
      link = NavigationLink.find_or_initialize_by(name: name, url: url)
      link.assign_attributes(icon: nav_icon(icon), display_to: :all, position: position, section: section)
      link.save!
    end

    def setup_navigation_links
      CHANNELS.each_with_index do |channel, index|
        upsert_nav(name: channel[:name], url: "/t/#{channel[:slug]}", icon: channel[:icon],
                   position: NAV_START + index, section: :default)
      end
      PAGES.each_with_index do |(slug, page), index|
        upsert_nav(name: page[:title], url: "/#{slug}", icon: page[:icon],
                   position: NAV_START + index, section: :other)
      end
      say "navigation links diterapkan"
    end

    # Tautan bawaan upstream berbahasa Inggris dibuat `navigation_links:create` saat boot
    # (selama belum ada admin). Hanya record dengan nama Inggris persis yang disentuh;
    # nama hasil edit admin dibiarkan.
    def localize_default_navigation_links
      LOCALIZED_NAV_LINKS.each do |rule|
        NavigationLink.where(name: rule[:name]).find_each do |link|
          next unless NavigationLink.normalize_url(link.url) == rule[:url]

          localize_nav_link(link, rule)
        end
      end
      say "navigation links bawaan Inggris dilokalkan"
    end

    def localize_nav_link(link, rule)
      if rule[:action] == :delete || nav_link_exists?(rule[:to], rule[:url], link)
        link.destroy!
      else
        link.update!(name: rule[:to])
      end
    end

    def nav_link_exists?(name, url, link)
      NavigationLink.where(name: name, url: url, subforem_id: link.subforem_id).where.not(id: link.id).exists?
    end

    # Flag :opini_home dinyalakan hanya saat belum pernah ada, supaya pilihan admin menang.
    def setup_home_flag
      if ENV["OPINI_HOME_ENABLED"] == "false"
        say "LEWATI flag #{Opini::Home::FLAG}: OPINI_HOME_ENABLED=false"
      elsif FeatureFlag.exist?(Opini::Home::FLAG)
        say "flag #{Opini::Home::FLAG} sudah ada; tidak diubah"
      else
        FeatureFlag.enable(Opini::Home::FLAG)
        say "flag #{Opini::Home::FLAG} dinyalakan"
      end
    end

    def bust_caches
      Settings::General.admin_action_taken_at = Time.current
      subforem_ids = [nil, *Subforem.ids]
      Rails.cache.delete("navigation_links")
      [true, false].product(subforem_ids).each do |signed, subforem_id|
        Rails.cache.delete("navigation_links-#{signed}-#{subforem_id}")
      end
    end

    def setup_pages
      PAGES.each do |slug, meta|
        page = Page.find_or_initialize_by(slug: slug, subforem_id: nil)
        if page.persisted? && page.body_markdown.to_s.exclude?(MANAGED_MARKER)
          say "LEWATI page #{slug}: sudah ada dan bukan dikelola opini:setup"
          next
        end

        page.assign_attributes(
          title: meta[:title], description: "#{meta[:title]} #{community_name}",
          body_markdown: page_body(slug), template: "contained", is_top_level_path: true
        )
        page.save!
      end
      say "pages diterapkan"
    end

    def community_name
      Settings::Community.community_name
    end

    def page_body(slug)
      body = Opini::PageContent.public_send(slug.tr("-", "_"), community_name)
      "#{DRAFT_BANNER}\n\n#{body.strip}\n\n#{MANAGED_MARKER}\n"
    end
  end
end
