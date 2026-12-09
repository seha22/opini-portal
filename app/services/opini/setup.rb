module Opini
  # Menerapkan konfigurasi F1 Opini Portal ke DB hanya lewat model bawaan Forem
  # (Settings::*, Tag, NavigationLink, Page). Idempoten: aman dijalankan berulang.
  #
  # Logo TIDAK diatur di sini; unggah lewat Admin > Customization > Config.
  class Setup
    MANAGED_MARKER = "<!-- opini:managed -->".freeze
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

    # Fork Opini Portal (F6): peta kunci Settings::SMTP ke ENV. Baris DB kosong diisi dari sini;
    # nilai admin yang sudah terisi tidak ditimpa. Password tidak pernah dicetak.
    SMTP_ENV = {
      address: "SMTP_ADDRESS",
      port: "SMTP_PORT",
      authentication: "SMTP_AUTHENTICATION",
      user_name: "SMTP_USER_NAME",
      password: "SMTP_PASSWORD",
      domain: "SMTP_DOMAIN",
      from_email_address: "DEFAULT_EMAIL",
      reply_to_email_address: "DEFAULT_EMAIL"
    }.freeze
    SMTP_REQUIRED_KEYS = %i[address user_name password].freeze

    # Tautan bawaan upstream berbahasa Inggris (dibuat `navigation_links:create`) dan penanganannya.
    # :rename = ganti nama jika belum ada padanan; :delete = hanya hapus bila padanan sudah ada.
    LOCALIZED_NAV_LINKS = [
      { name: "Terms of Use", url: "/terms", action: :rename, to: "Ketentuan Penggunaan" },
      { name: "Code of Conduct", url: "/code-of-conduct", action: :rename, to: "Pedoman Komunitas" },
      { name: "Privacy Policy", url: "/privacy", action: :rename, to: "Kebijakan Privasi" },
      { name: "Contact", url: "/contact", action: :delete, to: "Kontak Pengaduan" },
      { name: "Home", url: "/", action: :rename, to: "Beranda" },
      { name: "Reading List", url: "/readinglist", action: :rename, to: "Daftar Bacaan" },
    ].freeze

    # key = slug Page (route bawaan Forem memakai slug ini); nav = label tautan footer (section other)
    PAGES = {
      "about" => { title: "Tentang Portal", icon: "smart" },
      "code-of-conduct" => {
        title: "Pedoman Komunitas", icon: "thumb-up", legacy_title: "Pedoman Komunitas & Komentar"
      },
      "terms" => { title: "Ketentuan Penggunaan", icon: "look" },
      "privacy" => { title: "Kebijakan Privasi", icon: "suspicious" },
      "contact" => { title: "Kontak Pengaduan", icon: "contact" }
    }.freeze

    # Fork Opini Portal (F8): halaman Kriteria Kurasi hanya dibuat saat kurasi dinyalakan
    # (`opini:curation:enable`), supaya flag mati tidak menambah halaman publik. Idempoten.
    CURATION_PAGE = { slug: "kriteria-kurasi", title: "Kriteria Kurasi", icon: "thumb-up" }.freeze

    # Fork Opini Portal (F10): halaman bantuan Topik Pilihan & Kegiatan, dibuat saat `opini:programs:enable`.
    PROGRAMS_PAGE = { slug: "program-topik", title: "Program Topik Pilihan & Kegiatan", icon: "smart" }.freeze

    # Fork Opini Portal (F11): halaman kriteria lencana, dibuat saat setup lencana.
    BADGES_PAGE = { slug: "lencana-penulis-terpercaya", title: "Lencana Penulis Terpercaya", icon: "thumb-up" }.freeze

    def self.ensure_badges_page(io = $stdout)
      new(io: io).ensure_badges_page
    end

    def self.call(io: $stdout)
      new(io: io).call
    end

    def self.ensure_curation_page(io = $stdout)
      new(io: io).ensure_curation_page
    end

    def self.ensure_programs_page(io = $stdout)
      new(io: io).ensure_programs_page
    end

    def initialize(io: $stdout)
      @io = io
    end

    def ensure_curation_page
      @changed = false
      apply_page(CURATION_PAGE[:slug], CURATION_PAGE)
      say "halaman #{CURATION_PAGE[:slug]} diterapkan"
      Settings::General.admin_action_taken_at = Time.current if @changed
    end

    def ensure_badges_page
      @changed = false
      apply_page(BADGES_PAGE[:slug], BADGES_PAGE)
      say "halaman #{BADGES_PAGE[:slug]} diterapkan"
      Settings::General.admin_action_taken_at = Time.current if @changed
    end

    def ensure_programs_page
      @changed = false
      apply_page(PROGRAMS_PAGE[:slug], PROGRAMS_PAGE)
      say "halaman #{PROGRAMS_PAGE[:slug]} diterapkan"
      Settings::General.admin_action_taken_at = Time.current if @changed
    end

    def call
      @changed = false
      setup_branding
      setup_locale
      setup_tags
      setup_navigation_links
      localize_default_navigation_links
      report_duplicate_channel_links
      setup_pages
      setup_report_link
      setup_home_flag
      setup_article_flag
      setup_editor_flag
      setup_profile_flag
      setup_channel_moderation_flag
      report_review_flag
      report_curation_flag
      report_reactions_flag
      report_programs_flag
      report_badges_flag
      report_kinds_flag
      setup_smtp
      setup_contact_email
      report_governance
      bust_caches
      true
    end

    private

    attr_reader :io

    def say(message)
      io.puts("[opini:setup] #{message}")
    end

    # Nilai kosong, bawaan Forem, dan nilai persis placeholder fork masih dianggap belum diubah.
    # Settings tidak menyimpan asal nilainya, sehingga pilihan admin yang identik juga bisa diseed ulang.
    # OPINI_FORCE_BRANDING=true mengizinkan penimpaan nilai lain.
    def apply_setting(klass, name, env_key, fallback)
      current = klass.public_send(name)
      return unless force_branding? || placeholder?(klass, name, current, fallback)

      write_setting(klass, name, current, ENV[env_key].presence || fallback)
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
      apply_locale(Settings::UserExperience, :default_locale,
                   supported: Constants::Settings::UserExperience::SUPPORTED_LOCALES.key?("id"))
      apply_locale(Settings::General, :default_content_language, supported: Languages::Detection.codes.include?("id"))
    end

    def apply_locale(klass, name, supported:)
      return say "LEWATI #{name}: 'id' tidak didukung" unless supported

      current = klass.public_send(name)
      return unless current == klass.get_default(name) || ENV["OPINI_FORCE_LOCALE"] == "true"

      write_setting(klass, name, current, "id")
    end

    def write_setting(klass, name, current, value)
      return if current == value

      klass.public_send(:"#{name}=", value)
      @changed = true
    end

    def save_if_changed(record)
      return unless record.new_record? || record.has_changes_to_save?

      record.save!
      @changed = true
    end

    # Keputusan F1: atribut tag kanal kanonik. Aturan kanal buatan admin dipertahankan bila terisi.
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
        save_if_changed(tag)
      end
      say "#{CHANNELS.size} tag kanal diterapkan"
    end

    def nav_icon(icon_name)
      Rails.root.join("app/assets/images/twemoji/#{icon_name}.svg").read.strip
    end

    # Fork Opini Portal (UX2): `legacy_name` = nama lama tautan (sebelum rename ke "Pedoman Komunitas"), supaya
    # tautan lama dipakai ulang dan tidak muncul ganda sebelum `opini:uiux:apply` dijalankan.
    def upsert_nav(name:, url:, icon:, position:, section:, legacy_name: nil)
      link = NavigationLink.find_by(name: name, url: url)
      link ||= NavigationLink.find_by(name: legacy_name, url: url) if legacy_name
      link ||= NavigationLink.new(name: name, url: url)
      link.name = name
      link.assign_attributes(icon: nav_icon(icon), display_to: :all, position: position, section: section)
      save_if_changed(link)
    end

    # Keputusan F1: posisi dan atribut navigasi kanal mengikuti definisi kanonik di atas.
    def setup_navigation_links
      CHANNELS.each_with_index do |channel, index|
        upsert_nav(name: channel[:name], url: "/t/#{channel[:slug]}", icon: channel[:icon],
                   position: NAV_START + index, section: :default)
      end
      PAGES.each_with_index do |(slug, page), index|
        upsert_nav(name: page[:title], url: "/#{slug}", icon: page[:icon],
                   position: NAV_START + index, section: :other, legacy_name: page[:legacy_title])
      end
      say "navigation links diterapkan"
    end

    # Tautan bawaan upstream berbahasa Inggris dibuat `navigation_links:create` saat boot
    # (selama belum ada admin). Cocokkan nama dan URL bawaan persis, termasuk bentuk absolut lokal.
    def localize_default_navigation_links
      LOCALIZED_NAV_LINKS.each do |rule|
        urls = [rule[:url], URL.url(rule[:url])]
        NavigationLink.where(name: rule[:name], url: urls).find_each { |link| localize_nav_link(link, rule, urls) }
      end
      say "navigation links bawaan Inggris dilokalkan"
    end

    # Fork Opini Portal (UX3, UX-03c): hanya melaporkan tautan kanal ganda (nama lain, url kanal sama) yang
    # dibuat admin; tidak dihapus di sini. Penghapusan "Hiburan & Sport" lewat `opini:uiux:apply`.
    def report_duplicate_channel_links
      duplicates = CHANNELS.flat_map do |channel|
        path = "/t/#{channel[:slug]}"
        NavigationLink.where(url: [path, URL.url(path)]).where.not(name: channel[:name]).map do |link|
          "\"#{link.name}\" (#{link.url})"
        end
      end
      if duplicates.empty?
        say "tautan kanal tidak ada yang ganda"
      else
        say "PERHATIAN tautan ke url kanal dengan nama berbeda: #{duplicates.join(', ')}; " \
            "periksa di Admin > Navigation (\"Hiburan & Sport\" dihapus lewat `opini:uiux:apply`)"
      end
    end

    def localize_nav_link(link, rule, urls)
      if NavigationLink.exists?(name: rule[:to], url: urls, subforem_id: link.subforem_id)
        link.destroy!
        @changed = true
      elsif rule[:action] == :rename
        link.name = rule[:to]
        save_if_changed(link)
      end
    end

    # Flag :opini_home / :opini_article / :opini_editor / :opini_profile dinyalakan hanya saat belum
    # pernah ada, supaya pilihan admin menang.
    def setup_home_flag
      setup_flag(Opini::Home::FLAG, "OPINI_HOME_ENABLED")
    end

    def setup_article_flag
      setup_flag(Opini::Reading::FLAG, "OPINI_ARTICLE_ENABLED")
    end

    def setup_editor_flag
      setup_flag(Opini::Editor::FLAG, "OPINI_EDITOR_ENABLED")
    end

    def setup_profile_flag
      setup_flag(Opini::AuthorProfile::FLAG, "OPINI_PROFILE_ENABLED")
    end

    # Fork Opini Portal (F5b): moderator kanal boleh hide komentar dan kunci diskusi.
    def setup_channel_moderation_flag
      setup_flag(Opini::ChannelModeration::FLAG, "OPINI_CHANNEL_MOD_ENABLED")
    end

    # F7a: antrean tinjauan mengubah alur terbit, jadi TIDAK dinyalakan otomatis; hanya dilaporkan.
    # Nyalakan manual: `bin/rails opini:review:enable`.
    def report_review_flag
      say Opini::Review::Status.flag_line
    end

    # F8: kurasi terlihat TIDAK dinyalakan otomatis; hanya dilaporkan. Nyalakan: `bin/rails opini:curation:enable`.
    def report_curation_flag
      say Opini::Curation.flag_line
    end

    # F9: label reaksi Indonesia TIDAK dinyalakan otomatis; hanya dilaporkan (`bin/rails opini:reactions:enable`).
    def report_reactions_flag
      say Opini::Reactions.flag_line
    end

    # F10: Topik Pilihan/Kegiatan TIDAK dinyalakan otomatis; hanya dilaporkan (`bin/rails opini:programs:enable`).
    def report_programs_flag
      say Opini::Programs.flag_line
    end

    # F11: lencana Penulis Terpercaya TIDAK dinyalakan otomatis; hanya dilaporkan (`bin/rails opini:badges:enable`).
    def report_badges_flag
      say Opini::WriterBadge.flag_line
    end

    def report_kinds_flag
      say Opini::ArticleKinds.flag_line
    end

    def setup_flag(flag, env_name)
      if ENV[env_name] == "false"
        say "LEWATI flag #{flag}: #{env_name}=false"
      elsif FeatureFlag.exist?(flag)
        say "flag #{flag} sudah ada; tidak diubah"
      else
        @changed = true if FeatureFlag.enable(flag)
        say "flag #{flag} dinyalakan"
      end
    end

    def setup_report_link
      path = "/report-abuse"
      if NavigationLink.exists?(url: [path, URL.url(path)])
        say "tata kelola: tautan /report-abuse sudah tersedia"
        return
      end

      upsert_nav(name: "Laporkan Pelanggaran", url: path, icon: "flag",
                 position: NAV_START + PAGES.size, section: :other)
      say "tata kelola: tautan /report-abuse ditambahkan"
    end

    def setup_smtp
      filled = []
      skipped = []
      missing = []
      SMTP_ENV.each do |key, env_key|
        stored = smtp_stored(key)
        if stored.present?
          skipped << key
          next
        end
        env_val = ENV[env_key].presence
        if env_val.blank?
          missing << key if SMTP_REQUIRED_KEYS.include?(key)
          next
        end
        value = key == :port ? env_val.to_i : env_val
        Settings::SMTP.public_send(:"#{key}=", value)
        @changed = true
        filled << key
      end
      say "smtp: diisi dari ENV (#{filled.join(', ')})" if filled.any?
      say "smtp: sudah terisi, tidak diubah (#{skipped.join(', ')})" if skipped.any?
      say "smtp: ENV belum lengkap (#{missing.join(', ')})" if missing.any?
      say "smtp: #{ForemInstance.smtp_enabled? ? 'aktif' : 'belum aktif'}"
    end

    def smtp_stored(key)
      Settings::SMTP.find_by(var: key.to_s, subforem_id: nil)&.value
    end

    def setup_contact_email
      stored = Settings::General.find_by(var: "contact_email", subforem_id: nil)&.value
      if stored.present?
        say "tata kelola: contact_email sudah terisi; tidak diubah"
        return
      end

      value = ENV["DEFAULT_EMAIL"].presence
      if value.blank?
        say "tata kelola: contact_email kosong (DEFAULT_EMAIL juga kosong)"
        return
      end
      Settings::General.contact_email = value
      @changed = true
      say "tata kelola: contact_email diisi dari DEFAULT_EMAIL"
    end

    # Setelan keamanan dilaporkan agar pemilik dapat memilih nilainya di admin.
    def report_governance
      say "tata kelola: new_user_status=#{Settings::Authentication.new_user_status} " \
          "invite_only_mode=#{Settings::Authentication.invite_only_mode} " \
          "comment_antispam_creation=#{Settings::RateLimit.comment_antispam_creation} " \
          "spam_trigger_terms=#{Settings::RateLimit.spam_trigger_terms.size} istilah"
      say "tata kelola: contact_email #{Settings::General.contact_email.present? ? 'terisi' : 'kosong'}"
      missing = PAGES.keys.reject { |slug| Page.exists?(slug: slug, subforem_id: nil) }
      pages_status = missing.empty? ? "#{PAGES.size} halaman tersedia" : "halaman belum ada: #{missing.join(', ')}"
      say "tata kelola: #{pages_status}"
    end

    def bust_caches
      subforem_ids = [nil, *Subforem.ids]
      Rails.cache.delete("navigation_links")
      [true, false].product(subforem_ids).each do |signed, subforem_id|
        Rails.cache.delete("navigation_links-#{signed}-#{subforem_id}")
      end
      clear_channel_caches(subforem_ids)
      Settings::General.admin_action_taken_at = Time.current if @changed
    end

    def clear_channel_caches(subforem_ids)
      I18n.available_locales.product(subforem_ids).each do |locale, subforem_id|
        scope = { locale: locale, subforem_id: subforem_id }
        Rails.cache.delete(Opini::Home.cache_key("channel-tag-ids", **scope))
        Rails.cache.delete(Opini::Home.cache_key("channel-activity", **scope))
        Rails.cache.delete(Opini::Home.cache_key("trending-tags", Opini::Home::Queries::TRENDING_LIMIT, **scope))
      end
    end

    def setup_pages
      PAGES.each { |slug, meta| apply_page(slug, meta) }
      # F8: halaman kriteria kurasi ikut dirawat hanya bila kurasi sudah dinyalakan
      apply_page(CURATION_PAGE[:slug], CURATION_PAGE) if Opini::Curation.enabled?
      apply_page(PROGRAMS_PAGE[:slug], PROGRAMS_PAGE) if Opini::Programs.enabled? # F10
      apply_page(BADGES_PAGE[:slug], BADGES_PAGE) if Opini::WriterBadge.enabled? # F11
      say "pages diterapkan"
    end

    # Tidak menimpa halaman yang sudah ada dan bukan dikelola opini:setup (mis. sudah diedit admin).
    def apply_page(slug, meta)
      page = Page.find_or_initialize_by(slug: slug, subforem_id: nil)
      if page.persisted? && page.body_markdown.to_s.exclude?(MANAGED_MARKER)
        say "LEWATI page #{slug}: sudah ada dan bukan dikelola opini:setup"
        return
      end

      page.assign_attributes(
        title: meta[:title], description: "#{meta[:title]} #{community_name}",
        body_markdown: page_body(slug), template: "contained", is_top_level_path: true
      )
      save_if_changed(page)
    end

    def community_name
      Settings::Community.community_name
    end

    def page_body(slug)
      body = Opini::PageContent.public_send(slug.tr("-", "_"), community_name)
      # Fork Opini Portal (UX1): banner DRAFT tidak dipasang lagi (teks sudah final, keputusan pemilik).
      "#{body.strip}\n\n#{MANAGED_MARKER}\n"
    end
  end
end
