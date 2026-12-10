require "rails_helper"

# Sprint 1A (review UI/UX staging): beranda dan feed.
RSpec.describe "Opini Sprint 1A home" do
  def doc
    Nokogiri::HTML(response.body)
  end

  before do
    Rails.cache.clear
    Opini::Setup.call(io: StringIO.new)
    FeatureFlag.disable(:opini_editor)
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(true)
    allow(Settings::UserExperience).to receive_messages(home_feed_minimum_score: 0, index_minimum_score: 0)
  end

  it "lists score 0 articles in the Terbaru tab" do
    create(:article, :past, past_published_at: 1.hour.ago, score: 0, title: "Tulisan Nol Satu")
    create(:article, :past, past_published_at: 2.hours.ago, score: 0, title: "Tulisan Nol Dua")
    get root_path
    titles = doc.css(".opini-feed .opini-card__link").map(&:text)
    expect(titles).to include("Tulisan Nol Satu", "Tulisan Nol Dua")
  end

  it "renders the footer on the opini home" do
    get root_path
    expect(doc.at_css("footer#footer")).to be_present
  end

  it "keeps a single write button outside the page body: none in the channel bar for anon or signed-in users" do
    get root_path
    expect(doc.css("#opini-channel-bar a[href='/new']")).to be_empty
    sign_in create(:user)
    get root_path
    expect(doc.css("#opini-channel-bar a[href='/new']")).to be_empty
    expect(doc.css(".opini-home .opini-cta")).to be_empty
    expect(doc.css(".opini-write-cta").size).to eq(1)
  end

  it "makes tab links anchor-safe and exposes the hooks used by the tab switcher" do
    create(:article, :past, past_published_at: 1.hour.ago, score: 0)
    get root_path
    nav = doc.at_css("nav.opini-feed-tabs[data-opini-feed-tabs]#tulisan")
    expect(nav).to be_present
    expect(nav.css("a").pluck("href")).to all(end_with("#tulisan"))
    expect(doc.at_css("[data-opini-tabs-status][aria-live='polite']")).to be_present
  end

  it "renders card stats as visible text without icons or duplicate screen-reader text" do
    article = create(:article, :past, past_published_at: 1.hour.ago, score: 0)
    article.update_columns(public_reactions_count: 3, comments_count: 0)
    get root_path
    stats = doc.at_css(".opini-feed .opini-card__stats")
    expect(stats.css("svg, .screen-reader-only")).to be_empty
    expect(stats.text.squish).to match(/\A3 \S+ · 0 komentar\z/)
  end

  it "shows trending topics only once (top strip, not in the sidebar)" do
    create(:article, :past, tags: "pemilu", past_published_at: 1.hour.ago, score: 5)
    get root_path
    expect(doc.css(".opini-trending").size).to eq(1)
    expect(doc.css(".opini-topics")).to be_empty
    expect(response.body.scan(I18n.t("views.opini.trending.label")).size).to eq(1)
  end

  describe "stylesheet sources" do
    let(:home_scss) { Rails.root.join("app/assets/stylesheets/opini/_home.scss").read }
    let(:card_scss) { Rails.root.join("app/assets/stylesheets/opini/_card.scss").read }

    it "overrides the core rule that hides the footer on the stories index" do
      expect(home_scss).to include("body:has(.opini-home) .stories-index + #footer.crayons-footer")
    end

    it "does not clamp the headline title nor crop the top of the hero cover" do
      large = card_scss[/&--large \{.*?\n  \}\n/m]
      expect(large).to include("-webkit-line-clamp: unset")
      expect(large).to include("object-position: center top")
    end
  end
end
