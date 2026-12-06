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
end
