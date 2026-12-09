require "rails_helper"

RSpec.describe Opini::Setup do
  def run_setup
    described_class.call(io: StringIO.new)
  end

  def stub_env(values)
    allow(ENV).to receive(:[]).and_call_original
    values.each { |key, value| allow(ENV).to receive(:[]).with(key).and_return(value) }
  end

  let(:slugs) { described_class::CHANNELS.pluck(:slug) }

  def counts
    [Tag.count, NavigationLink.count, Page.count]
  end

  it "is idempotent" do
    run_setup
    expect { run_setup }.not_to(change { counts })
  end

  it "keeps the admin cache timestamp on a no-op run" do
    run_setup
    Settings::General.admin_action_taken_at = 1.day.ago
    expect { run_setup }.not_to change(Settings::General, :admin_action_taken_at)
  end

  it "seeds Indonesian when both settings are still at the Forem defaults" do
    run_setup
    expect(Settings::UserExperience.default_locale).to eq("id")
    expect(Settings::General.default_content_language).to eq("id")
  end

  it "preserves the admin locale and content language" do
    Settings::UserExperience.default_locale = "fr"
    Settings::General.default_content_language = "pt"
    run_setup
    expect(Settings::UserExperience.default_locale).to eq("fr")
    expect(Settings::General.default_content_language).to eq("pt")
  end

  it "sets both locale defaults to Indonesian when OPINI_FORCE_LOCALE=true" do
    Settings::UserExperience.default_locale = "fr"
    Settings::General.default_content_language = "pt"
    stub_env("OPINI_FORCE_LOCALE" => "true")
    run_setup
    expect(Settings::UserExperience.default_locale).to eq("id")
    expect(Settings::General.default_content_language).to eq("id")
  end

  it "creates 9 supported channel tags with display names" do
    run_setup
    tags = Tag.where(name: slugs)
    expect(tags.count).to eq(9)
    expect(tags.all?(&:supported)).to be(true)
    expect(Tag.find_by(name: "nasional").pretty_name).to eq("Nasional & Publik")
    expect(tags.pluck(:bg_color_hex).uniq.size).to eq(9)
  end

  it "does not touch other tags" do
    other = create(:tag, name: "lainnya", supported: false)
    run_setup
    expect(other.reload.supported).to be(false)
  end

  it "creates 9 channel navigation links and 5 governance links" do
    run_setup
    expect(NavigationLink.default_section.where(url: slugs.map { |s| "/t/#{s}" }).count).to eq(9)
    expect(NavigationLink.other_section.where(url: %w[/about /code-of-conduct /terms /privacy /contact]).count).to eq(5)
  end

  it "creates Indonesian pages without the draft banner (UX1)" do
    run_setup
    pages = Page.where(slug: described_class::PAGES.keys)
    expect(pages.count).to eq(5)
    expect(pages.none? { |p| p.body_markdown.include?("DRAFT") }).to be(true)
    expect(pages.all? { |p| p.body_markdown.include?(described_class::MANAGED_MARKER) }).to be(true)
    expect(pages.all? { |p| p.processed_html.present? }).to be(true)
  end

  it "does not overwrite a manually edited page" do
    create(:page, slug: "terms", title: "Buatan admin", body_markdown: "Teks admin", is_top_level_path: true)
    run_setup
    expect(Page.find_by(slug: "terms").body_markdown).to eq("Teks admin")
  end

  it "applies branding from ENV" do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("OPINI_COMMUNITY_NAME").and_return("Portal Uji")
    run_setup
    expect(Settings::Community.community_name).to eq("Portal Uji")
  end

  it "keeps a name already customized by an admin when ENV is unset" do
    Settings::Community.community_name = "Nama Admin"
    run_setup
    expect(Settings::Community.community_name).to eq("Nama Admin")
  end

  describe "branding seed" do
    it "keeps an admin-customized name even when OPINI_COMMUNITY_NAME is set" do
      Settings::Community.community_name = "Nama Admin"
      stub_env("OPINI_COMMUNITY_NAME" => "Portal Uji")
      run_setup
      expect(Settings::Community.community_name).to eq("Nama Admin")
    end

    it "overrides the admin value only when OPINI_FORCE_BRANDING=true" do
      Settings::Community.community_name = "Nama Admin"
      stub_env("OPINI_COMMUNITY_NAME" => "Portal Uji", "OPINI_FORCE_BRANDING" => "true")
      run_setup
      expect(Settings::Community.community_name).to eq("Portal Uji")
    end

    it "does not replace the seeded name on later runs when ENV changes" do
      stub_env("OPINI_COMMUNITY_NAME" => "Portal Uji")
      run_setup
      stub_env("OPINI_COMMUNITY_NAME" => "Nama Lain")
      run_setup
      expect(Settings::Community.community_name).to eq("Portal Uji")
    end

    it "does not touch the logo" do
      expect { run_setup }.not_to change(Settings::General, :original_logo)
    end
  end

  describe "default English navigation links" do
    def create_link(name, url, section: :other)
      create(:navigation_link, name: name, url: url, section: section)
    end

    it "removes upstream English duplicates and leaves the localized link once" do
      create_link("Terms of Use", "/terms")
      create_link("Code of Conduct", "/code-of-conduct")
      create_link("Privacy Policy", "/privacy")
      create_link("Contact", "/contact", section: :default)
      run_setup
      names = NavigationLink.pluck(:name)
      expect(names).not_to include("Terms of Use", "Code of Conduct", "Privacy Policy", "Contact")
      expect(NavigationLink.where(url: "/terms").pluck(:name)).to eq(["Ketentuan Penggunaan"])
      expect(NavigationLink.where(url: "/contact").pluck(:name)).to eq(["Kontak Pengaduan"])
    end

    it "reuses a link still named with the legacy title instead of adding a duplicate (UX2)" do
      legacy = create_link("Pedoman Komunitas & Komentar", "/code-of-conduct")
      run_setup
      expect(NavigationLink.where(url: "/code-of-conduct").pluck(:id, :name)).to eq([[legacy.id, "Pedoman Komunitas"]])
    end

    it "creates the link as Pedoman Komunitas on a fresh install (UX2)" do
      run_setup
      expect(NavigationLink.where(url: "/code-of-conduct").pluck(:name)).to eq(["Pedoman Komunitas"])
      expect(Page.find_by(slug: "code-of-conduct").title).to eq("Pedoman Komunitas")
    end

    it "renames Home and Reading List" do
      create_link("Home", "/", section: :default)
      create_link("Reading List", "/readinglist", section: :default)
      run_setup
      expect(NavigationLink.where(url: "/").pluck(:name)).to eq(["Beranda"])
      expect(NavigationLink.where(url: "/readinglist").pluck(:name)).to eq(["Daftar Bacaan"])
    end

    it "preserves Home and Reading List if the admin edited either name or URL" do
      home = create_link("Start here", "/", section: :default)
      home_elsewhere = create_link("Home", "/start", section: :default)
      reading = create_link("Library", "/readinglist", section: :default)
      reading_elsewhere = create_link("Reading List", "/library", section: :default)
      run_setup
      expect([home.reload.name, home_elsewhere.reload.name, reading.reload.name, reading_elsewhere.reload.name])
        .to eq(["Start here", "Home", "Library", "Reading List"])
    end

    it "preserves an absolute Home URL with an admin-selected filter" do
      home = create_link("Home", "/", section: :default)
      home.update_columns(url: "#{URL.url('/')}?filter=pilihan")
      run_setup
      expect(home.reload.name).to eq("Home")
    end

    it "preserves Contact if the exact localized replacement has not been persisted" do
      contact = create_link("Contact", "/contact", section: :default)
      create_link("Kontak Pengaduan", "/elsewhere")
      create_link("Hubungi Kami", "/contact")
      setup = described_class.new(io: StringIO.new)
      allow(setup).to receive(:setup_navigation_links)
      setup.call
      expect(NavigationLink.exists?(contact.id)).to be(true)
    end

    it "does not touch links whose name was edited by an admin" do
      create_link("Syarat Kami", "/terms")
      create_link("Terms of Use", "/elsewhere")
      run_setup
      expect(NavigationLink.where(name: "Syarat Kami", url: "/terms")).to exist
      expect(NavigationLink.where(name: "Terms of Use", url: "/elsewhere")).to exist
    end
  end

  describe "opini_review feature flag (F7a)" do
    after { FeatureFlag.remove(:opini_review) if FeatureFlag.exist?(:opini_review) }

    it "never creates or enables the flag and reports its status" do
      io = StringIO.new
      described_class.call(io: io)
      expect(FeatureFlag.exist?(:opini_review)).to be(false)
      expect(io.string).to include("flag opini_review: mati (belum dibuat)")
    end

    it "keeps an enabled flag as is" do
      FeatureFlag.enable(:opini_review)
      io = StringIO.new
      described_class.call(io: io)
      expect(FeatureFlag.enabled?(:opini_review)).to be(true)
      expect(io.string).to include("flag opini_review: nyala")
    end
  end

  describe "opini_home feature flag" do
    def reset_flag
      %i[opini_home opini_article opini_editor opini_profile opini_channel_mod].each do |flag|
        FeatureFlag.remove(flag) if FeatureFlag.exist?(flag)
      end
    end

    before { reset_flag }

    after { reset_flag }

    it "enables the flag when it never existed" do
      run_setup
      expect(FeatureFlag.enabled?(:opini_home)).to be(true)
    end

    it "does not re-enable a flag an admin turned off" do
      run_setup
      FeatureFlag.disable(:opini_home)
      run_setup
      expect(FeatureFlag.enabled?(:opini_home)).to be(false)
    end

    it "skips the flag when OPINI_HOME_ENABLED=false" do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("OPINI_HOME_ENABLED").and_return("false")
      run_setup
      expect(FeatureFlag.exist?(:opini_home)).to be(false)
    end

    it "enables :opini_article once and keeps the admin's choice afterwards" do
      run_setup
      expect(FeatureFlag.enabled?(:opini_article)).to be(true)
      FeatureFlag.disable(:opini_article)
      run_setup
      expect(FeatureFlag.enabled?(:opini_article)).to be(false)
    end

    it "skips :opini_article when OPINI_ARTICLE_ENABLED=false" do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("OPINI_ARTICLE_ENABLED").and_return("false")
      run_setup
      expect(FeatureFlag.exist?(:opini_article)).to be(false)
    end

    %w[editor profile channel_mod].each do |name|
      flag = :"opini_#{name}"
      env_name = "OPINI_#{name.upcase}_ENABLED"

      it "enables :#{flag} once and keeps the admin's choice afterwards" do
        run_setup
        expect(FeatureFlag.enabled?(flag)).to be(true)
        FeatureFlag.disable(flag)
        run_setup
        expect(FeatureFlag.enabled?(flag)).to be(false)
      end

      it "skips :#{flag} when #{env_name}=false" do
        allow(ENV).to receive(:[]).and_call_original
        allow(ENV).to receive(:[]).with(env_name).and_return("false")
        run_setup
        expect(FeatureFlag.exist?(flag)).to be(false)
      end
    end
  end

  describe "cache busting" do
    it "bumps admin_action_taken_at and clears the navigation links cache" do
      Settings::General.admin_action_taken_at = 1.day.ago
      allow(Rails.cache).to receive(:delete).and_call_original
      run_setup
      expect(Settings::General.admin_action_taken_at).to be > 1.minute.ago
      expect(Rails.cache).to have_received(:delete).with("navigation_links")
      expect(Rails.cache).to have_received(:delete).with("navigation_links-true-")
      expect(Rails.cache).to have_received(:delete).with("navigation_links-false-")
    end

    it "clears stale channel IDs and activity in other locales and subforems" do
      store = ActiveSupport::Cache::MemoryStore.new
      allow(Rails).to receive(:cache).and_return(store)
      subforem = create(:subforem)

      prefix = "opini-home-v1/fr/#{subforem.id}"
      keys = %w[channel-tag-ids channel-activity trending-tags/10].map { |part| "#{prefix}/#{part}" }
      keys.each { |key| store.write(key, []) }
      run_setup
      expect(keys.select { |key| store.exist?(key) }).to be_empty
    end
  end

  describe "governance report (F5)" do
    it "adds a footer link for reports once" do
      io = StringIO.new
      described_class.call(io: io)
      run_setup
      expect(NavigationLink.other_section.where(url: "/report-abuse").pluck(:name)).to eq(["Laporkan Pelanggaran"])
      expect(io.string).to include("tata kelola: tautan /report-abuse ditambahkan")
    end

    it "preserves an existing report link configured by an admin" do
      link = create(:navigation_link, name: "Ajukan pengaduan", url: "/report-abuse", position: 4)
      expect { run_setup }.not_to change { link.reload.attributes }
      expect(NavigationLink.where(url: "/report-abuse").count).to eq(1)
    end

    it "reports moderation settings without changing them" do
      Settings::Authentication.new_user_status = "limited"
      Settings::RateLimit.comment_antispam_creation = 3
      io = StringIO.new
      described_class.call(io: io)
      expect(Settings::Authentication.new_user_status).to eq("limited")
      expect(Settings::RateLimit.comment_antispam_creation).to eq(3)
      expect(io.string).to include("tata kelola: new_user_status=limited")
      expect(io.string).to include("tata kelola: 5 halaman tersedia")
    end

    it "keeps the default moderation settings untouched" do
      watched = -> { [Settings::Authentication.new_user_status, Settings::RateLimit.spam_trigger_terms] }
      expect { run_setup }.not_to(change(&watched))
    end
  end

  describe "duplicate channel links (UX3, UX-03c)" do
    it "reports a duplicate link to a channel url, does not delete it, and never recreates Hiburan & Sport" do
      run_setup
      dup = create(:navigation_link, name: "Hiburan & Sport", url: "/t/hiburan", section: :default)
      io = StringIO.new
      described_class.call(io: io)
      expect(io.string).to include("nama berbeda: \"Hiburan & Sport\" (/t/hiburan)")
      expect(NavigationLink.exists?(dup.id)).to be(true)

      dup.destroy!
      io = StringIO.new
      described_class.call(io: io)
      expect(NavigationLink.where(name: "Hiburan & Sport")).to be_empty
      expect(NavigationLink.where(url: "/t/hiburan").pluck(:name)).to eq(["Hiburan & Komunitas"])
      expect(io.string).to include("tautan kanal tidak ada yang ganda")
    end
  end

  describe "SMTP from ENV (F6)" do
    def smtp_env(overrides = {})
      base = {
        "SMTP_ADDRESS" => "smtp-relay.example.test",
        "SMTP_PORT" => "587",
        "SMTP_AUTHENTICATION" => "login",
        "SMTP_USER_NAME" => "smtp-user@example.test",
        "SMTP_PASSWORD" => "smtp-secret-for-spec",
        "SMTP_DOMAIN" => "example.test",
        "DEFAULT_EMAIL" => "noreply@example.test"
      }.merge(overrides)
      allow(ENV).to receive(:[]).and_call_original
      base.each { |key, value| allow(ENV).to receive(:[]).with(key).and_return(value) }
    end

    def clear_smtp
      Settings::SMTP.delete_all
      Settings::SMTP.clear_cache
    end

    before { clear_smtp }

    after { clear_smtp }

    it "seeds blank SMTP settings from ENV and enables delivery" do # rubocop:disable RSpec/MultipleExpectations
      smtp_env
      io = StringIO.new
      described_class.call(io: io)
      expect(Settings::SMTP.address).to eq("smtp-relay.example.test")
      expect(Settings::SMTP.port).to eq(587)
      expect(Settings::SMTP.authentication).to eq("login")
      expect(Settings::SMTP.user_name).to eq("smtp-user@example.test")
      expect(Settings::SMTP.password).to eq("smtp-secret-for-spec")
      expect(Settings::SMTP.domain).to eq("example.test")
      expect(Settings::SMTP.from_email_address).to eq("noreply@example.test")
      expect(Settings::SMTP.reply_to_email_address).to eq("noreply@example.test")
      expect(ForemInstance.smtp_enabled?).to be(true)
      expect(io.string).to include("smtp: diisi dari ENV")
      expect(io.string).to include("smtp: aktif")
      expect(io.string).not_to include("smtp-secret-for-spec")
    end

    it "does not overwrite SMTP values already set by an admin" do
      smtp_env
      Settings::SMTP.address = "smtp.admin.test"
      Settings::SMTP.user_name = "admin-smtp"
      Settings::SMTP.password = "admin-secret"
      io = StringIO.new
      described_class.call(io: io)
      expect(Settings::SMTP.address).to eq("smtp.admin.test")
      expect(Settings::SMTP.user_name).to eq("admin-smtp")
      expect(Settings::SMTP.password).to eq("admin-secret")
      expect(io.string).to include("smtp: sudah terisi, tidak diubah")
      expect(io.string).not_to include("admin-secret")
    end

    it "replaces a blank stored SMTP password from ENV" do
      smtp_env
      Settings::SMTP.password = ""
      described_class.call
      expect(Settings::SMTP.password).to eq("smtp-secret-for-spec")
    end

    it "fills contact_email from DEFAULT_EMAIL when it is blank" do
      smtp_env
      Settings::General.where(var: "contact_email").delete_all
      Settings::General.clear_cache
      io = StringIO.new
      described_class.call(io: io)
      expect(Settings::General.contact_email).to eq("noreply@example.test")
      expect(io.string).to include("contact_email diisi dari DEFAULT_EMAIL")
    end

    it "leaves a contact_email the admin already set" do
      smtp_env
      Settings::General.contact_email = "redaksi@example.test"
      described_class.call
      expect(Settings::General.contact_email).to eq("redaksi@example.test")
    end
  end
end
