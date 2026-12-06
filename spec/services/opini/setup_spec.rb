require "rails_helper"

RSpec.describe Opini::Setup do
  def run_setup
    described_class.call(io: StringIO.new)
  end

  let(:slugs) { described_class::CHANNELS.pluck(:slug) }

  def counts
    [Tag.count, NavigationLink.count, Page.count]
  end

  it "is idempotent" do
    run_setup
    expect { run_setup }.not_to(change { counts })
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

  it "creates Indonesian draft pages" do
    run_setup
    pages = Page.where(slug: described_class::PAGES.keys)
    expect(pages.count).to eq(5)
    expect(pages.all? { |p| p.body_markdown.include?("DRAFT — menunggu review pemilik portal") }).to be(true)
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
    def stub_env(values)
      allow(ENV).to receive(:[]).and_call_original
      values.each { |key, value| allow(ENV).to receive(:[]).with(key).and_return(value) }
    end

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

    it "renames Home and Reading List" do
      create_link("Home", "/", section: :default)
      create_link("Reading List", "/readinglist", section: :default)
      run_setup
      expect(NavigationLink.where(url: "/").pluck(:name)).to eq(["Beranda"])
      expect(NavigationLink.where(url: "/readinglist").pluck(:name)).to eq(["Daftar Bacaan"])
    end

    it "does not touch links whose name was edited by an admin" do
      create_link("Syarat Kami", "/terms")
      create_link("Terms of Use", "/elsewhere")
      run_setup
      expect(NavigationLink.where(name: "Syarat Kami", url: "/terms")).to exist
      expect(NavigationLink.where(name: "Terms of Use", url: "/elsewhere")).to exist
    end
  end

  describe "opini_home feature flag" do
    def reset_flag
      FeatureFlag.remove(:opini_home) if FeatureFlag.exist?(:opini_home)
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
  end
end
