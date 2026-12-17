require "rails_helper"

RSpec.describe "Opini discovery" do
  before do
    FeatureFlag.enable(:opini_home)
    FeatureFlag.enable(:opini_article_kinds)
  end

  after do
    %i[opini_home opini_article_kinds].each { |flag| FeatureFlag.remove(flag) }
    Settings::Opini.clear_cache
  end

  def doc
    Nokogiri::HTML(response.body)
  end

  def publish(title, kind:, tags:, featured: false)
    create(:article, :past, title: title, opini_kind: kind, tags: tags, featured: featured)
  end

  it "offers the four destinations separately from official channels" do
    get "/"

    expect(doc.css("#opini-primary-nav a").pluck("href")).to eq(%w[/ /#tulisan /opini-cerita /topik])
    expect(doc.at_css("#tulisan")).to be_present
  end

  it "tags cached public pages for invalidation when article kinds are toggled" do
    create(:page, slug: "navigationpreview")

    get "/page/navigationpreview"
    expect(response.headers.fetch("Surrogate-Key").split).to include(Opini::ArticleKinds::SURROGATE_KEY)
    expect(doc.at_css("#opini-primary-nav a[href='/opini-cerita']")).to be_present

    FeatureFlag.disable(:opini_article_kinds)
    get "/page/navigationpreview"
    expect(response.headers.fetch("Surrogate-Key").split).to include(Opini::ArticleKinds::SURROGATE_KEY)
    expect(doc.at_css("#opini-primary-nav a[href='/opini-cerita']")).to be_nil
  end

  it "lists types across channels and applies the kind and editorial selection filters together" do
    opinion = publish("Opini dari kanal teknologi", kind: "opini", tags: "teknologi", featured: true)
    experience = publish("Pengalaman dari kanal budaya", kind: "pengalaman", tags: "budaya", featured: true)
    unfeatured = publish("Opini lain", kind: "opini", tags: "budaya")
    fact = publish("Tulisan fakta", kind: "fakta", tags: "teknologi")
    draft = create(:unpublished_article, opini_kind: "opini")

    get "/opini-cerita"

    expect(response).to have_http_status(:ok)
    paths = doc.css(".opini-card__link").pluck("href")
    expect(paths).to contain_exactly(opinion.path, experience.path, unfeatured.path)
    expect(response.body).not_to include(fact.title, draft.title)

    get "/opini-cerita", params: { kind: "opini", filter: "pilihan" }

    expect(doc.css(".opini-card__link").pluck("href")).to eq([opinion.path])
  end

  it "opens curated coverage and excludes unrelated and unpublished articles" do
    tag = create(:tag, name: "ruangkota", pretty_name: "Ruang Kota", short_summary: "Cerita dari ruang publik")
    create(:tag, name: "lainnya")
    Settings::Opini.liputan_tags = [tag.name]
    story = publish("Perspektif trotoar", kind: "opini", tags: "ruangkota, opini")
    publish("Kisah lain", kind: "pengalaman", tags: "lainnya")
    create(:unpublished_article, tag_list: tag.name, title: "Draf liputan")

    get "/topik"

    expect(response).to have_http_status(:ok)
    expect(doc.at_css("main a[href='/topik/ruangkota']")).to be_present
    expect(doc.at_css("main a[href='/topik/lainnya']")).to be_nil

    get "/topik/ruangkota"

    expect(doc.at_css("main h1").text).to eq("Ruang Kota")
    expect(doc.css(".opini-card__link").pluck("href")).to eq([story.path])
    expect(doc.at_css(".follow-action-button")).to be_present
    expect(response.body).not_to include("Draf liputan")

    expect { get "/topik/lainnya" }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "hides discovery pages when their flags are off" do
    FeatureFlag.disable(:opini_article_kinds)
    expect { get "/opini-cerita" }.to raise_error(ActiveRecord::RecordNotFound)

    FeatureFlag.disable(:opini_home)
    expect { get "/topik" }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
