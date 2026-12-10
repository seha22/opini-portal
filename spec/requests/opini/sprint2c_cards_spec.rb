require "rails_helper"

RSpec.describe "Opini card metadata" do
  let(:author) { create(:user, name: "Penulis Contoh") }
  let(:channel) { create(:tag, name: "opini", supported: true) }
  let(:fact) do
    create(:article, :past, user: author, tags: channel.name, score: 50, featured: true,
                            past_published_at: 2.hours.ago, opini_kind: "fakta", opini_unverified: true)
  end

  before do
    Rails.cache.clear
    allow(Settings::UserExperience).to receive(:default_locale).and_return("id")
    %i[opini_home opini_profile opini_curation opini_article_kinds opini_badges opini_reactions].each do |flag|
      allow(FeatureFlag).to receive(:enabled?).with(flag).and_return(true)
    end
    create(:badge_achievement, user: author, badge: create(:badge, slug: Opini::WriterBadge::SLUG))
  end

  def expect_fact_meta(card)
    expect(card).to be_present
    meta = card.at_css(".opini-card__meta")
    expect(meta.element_children.pluck("class"))
      .to eq(%w[opini-card__kind-row opini-card__byline opini-card__stats])
    expect(meta.at_css(".opini-kind").text).to eq("Fakta · Belum terverifikasi")
    help_trigger = meta.at_css("details > summary")
    help_link = meta.at_css("details a")
    expect(help_link["href"]).to eq("/kriteria-kurasi")
    expect(meta.at_css("##{help_trigger['aria-describedby']}").text).to eq(help_trigger["title"])

    byline = meta.at_css(".opini-card__byline")
    expect(byline.css(".opini-card__author, [data-writer-badge], .opini-card__badge, time").map(&:name))
      .to eq(%w[a a a time])
    expect(byline.css("a").pluck("href")).to eq(["/#{author.username}", "/lencana-penulis-terpercaya", "/t/opini"])
    expect(byline.at_css("time").text).to eq("sekitar 2 jam lalu")
    expect(meta.at_css(".opini-card__stats").text.squish).to eq("0 nilai · 0 komentar")
  end

  it "renders the same metadata for the hero, pick, list, popular, top rated and resurfaced cards" do
    # Kendalikan pemilihan ID agar setiap jalur render diuji tanpa bergantung pada peringkat.
    pick = create(:article, :past, user: author, tags: channel.name, score: 50,
                                   past_published_at: 2.hours.ago, opini_kind: "fakta", opini_unverified: true)
    allow(Opini::Home::Queries).to receive_messages(
      hero_ids: { headline: fact.id, picks: [pick.id], curated: true },
      feed_ids: { ids: [fact.id], has_next: false },
      popular_week_ids: [fact.id], resurfaced_ids: [fact.id]
    )
    allow(Opini::Reactions).to receive(:top_rated_ids).and_return([fact.id])
    # Sprint 2D: widget peringkat sidebar hanya tampil bila jumlah tulisan terbit >= ambang (default 30).
    allow(Opini::Home::Queries).to receive(:ranking_widgets_visible?).and_return(true)

    get root_path

    expect(response).to have_http_status(:ok)
    doc = Nokogiri::HTML(response.body)
    [".opini-hero .opini-card--large", ".opini-hero .opini-pick", "[data-opini-feed-list] .opini-card--list",
     "[aria-labelledby='opini-popular-title'] .opini-card--compact",
     "[aria-labelledby='opini-top-rated-title'] .opini-card--compact",
     ".opini-resurfaced .opini-card--list"].each do |selector|
      expect_fact_meta(doc.at_css(selector))
    end
    help_ids = doc.css(".opini-card__kind-help summary").pluck("aria-describedby")
    expect(help_ids.uniq).to eq(help_ids)
  end

  it "renders the same metadata on the official channel and author profile" do
    fact
    ["/t/opini", "/#{author.username}"].each do |path|
      get path

      expect(response).to have_http_status(:ok)
      expect_fact_meta(Nokogiri::HTML(response.body).at_css(".opini-card--list"))
    end
  end

  it "allows purging cached official channel cards when article kinds are enabled later" do
    fact
    allow(FeatureFlag).to receive(:enabled?).with(:opini_article_kinds).and_return(false)

    get "/t/opini"

    expect(response.headers["Surrogate-Key"].split).to include(Opini::ArticleKinds::SURROGATE_KEY)
    expect(Nokogiri::HTML(response.body).at_css(".opini-card__kind-row")).to be_nil
  end
end
