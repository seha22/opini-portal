require "rails_helper"

RSpec.describe "Opini Sprint 2D home" do
  include ActiveSupport::Testing::TimeHelpers
  let(:store) { ActiveSupport::Cache::MemoryStore.new }
  let(:ranking_titles) { %w[opini-popular-title opini-top-rated-title opini-channels-title opini-authors-title] }
  let(:author) { create(:user) }

  before do
    Opini::Setup.call(io: StringIO.new)
    FeatureFlag.disable(:opini_editor)
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(true)
    allow(FeatureFlag).to receive(:enabled?).with(:opini_reactions).and_return(true)
    allow(Rails).to receive(:cache).and_return(store)
    allow(ActionController::Base).to receive_messages(perform_caching: true, cache_store: store)
    allow_any_instance_of(ActionController::Base).to receive_messages(perform_caching: true, cache_store: store) # rubocop:disable RSpec/AnyInstance
  end

  after { Settings::Opini.clear_cache }

  def doc
    Nokogiri::HTML(response.body)
  end

  def publish(tags = "opini")
    create(:article, :past, user: author, tags: tags, past_published_at: 1.day.ago, score: 10)
  end

  it "renders six channel links, a disclosure with the other three, and all nine footer links" do
    get root_path
    primary = %w[opini nasional ekonomi teknologi humaniora budaya].map { |slug| "/t/#{slug}" }
    more = %w[kesehatan perjalanan hiburan].map { |slug| "/t/#{slug}" }
    expect(doc.css("#opini-channel-bar .opini-channel-bar__list a").pluck("href")).to eq(["/"] + primary)
    toggle = doc.at_css("#opini-channel-bar button[data-opini-channel-toggle]")
    expect(toggle["aria-expanded"]).to eq("false")
    expect(doc.css("##{toggle['aria-controls']}[hidden] a").pluck("href")).to eq(more)
    expect(doc.css("#footer a").pluck("href")).to include(*primary, *more)
  end

  it "invalidates the channel bar and sidebar fragments when the effective configuration changes" do
    publish
    get root_path
    expect(doc.at_css(".opini-sidebar")).to be_nil

    Opini::Config.set("primary_channels", "hiburan nasional ekonomi teknologi humaniora budaya")
    Opini::Config.set("ranking_widgets_min_articles", "1")
    get root_path
    expect(doc.css(".opini-channel-bar__list a").pluck("href")).to include("/t/hiburan")
    expect(doc.css("[data-opini-channel-more] a").pluck("href")).to include("/t/opini")
    expect(doc.at_css(".opini-sidebar")).to be_present
  end

  it "shows only the full-width feed at 29 published articles and renders the rankings at 30" do
    rated = publish
    create(:reaction, reactable: rated, category: "like", user: create(:user))
    28.times { publish }
    create(:article, published: false, user: author)

    get root_path
    expect(doc.css(".opini-home__body > *").pluck("class")).to eq(["opini-home__main"])
    expect(doc.at_css(".opini-home__body")["class"]).to eq("opini-home__body")
    expect(doc.at_css(".opini-feed-tabs a[href*='terpopuler']")).to be_present
    expect(doc.css(".opini-home .opini-cta, .opini-home a[href='/new']")).to be_empty

    publish("nasional")
    travel Opini::Home::Queries::FEED_TTL + 1.second do
      get root_path
      expect(doc.at_css(".opini-home__body--with-sidebar > aside")).to be_present
      expect(doc.css(".opini-sidebar h2").pluck("id")).to include(*ranking_titles)
      expect(doc.css(".opini-channels a").pluck("href")).to eq(%w[/t/opini /t/nasional])
      expect(doc.css(".opini-sidebar table, .opini-authors__count")).to be_empty
    end
  end
end
