require "rails_helper"

# Fork Opini Portal (UX3): penemuan konten (tab Pilihan, dedup hero, kanal kosong, sidebar kanal).
RSpec.describe "Opini UX3 discovery" do
  let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }

  def doc
    Nokogiri::HTML(response.body)
  end

  before do
    Rails.cache.clear
    Opini::Setup.call(io: StringIO.new)
    FeatureFlag.disable(:opini_editor)
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(true)
  end

  describe "feed tabs (UX-03b)" do
    it "hides the Pilihan tab while there is no featured article" do
      create(:article, :past, past_published_at: 1.day.ago, score: 5)
      get root_path
      expect(doc.css(".opini-feed-tabs a").map { |a| a.text.strip }).to eq(
        [I18n.t("views.opini.feed.tabs.terbaru"), I18n.t("views.opini.feed.tabs.terpopuler")],
      )
    end

    it "shows the Pilihan tab once a featured article exists (after the short cache expires)" do
      get root_path
      expect(doc.css(".opini-feed-tabs a").size).to eq(2)

      create(:article, :past, past_published_at: 1.day.ago, score: 5).update_columns(featured: true)
      Rails.cache.clear # setara TTL HERO_TTL (5 menit) habis
      get root_path
      expect(doc.css(".opini-feed-tabs a").pluck("href")).to include("/?filter=pilihan#tulisan")
    end

    it "still renders the existing empty message when ?filter=pilihan is opened while empty" do
      get root_path, params: { filter: "pilihan" }
      expect(response).to have_http_status(:ok)
      expect(doc.at_css(".opini-feed__empty").text).to eq(I18n.t("views.opini.feed.empty.pilihan"))
    end
  end

  describe "hero deduplication (UX-04a)" do
    it "does not repeat hero articles in the feed or the popular sidebar on page 1" do
      allow(Settings::Opini).to receive(:ranking_widgets_min_articles).and_return(2)
      hero = create(:article, :past, title: "Judul Hero Unik", past_published_at: 1.hour.ago, score: 50)
      hero.update_columns(featured: true)
      other = create(:article, :past, title: "Judul Biasa Unik", past_published_at: 2.hours.ago, score: 10)

      get root_path
      expect(doc.css(".opini-hero .opini-card__title a").map(&:text)).to include("Judul Hero Unik")
      feed_titles = doc.css(".opini-feed .opini-card__title a").map(&:text)
      expect(feed_titles).to eq(["Judul Biasa Unik"])
      expect(doc.css(".opini-sidebar .opini-popular .opini-card__link").map(&:text)).to eq([other.title])
    end

    it "still shows the feed on a small site that only has hero articles" do
      only = create(:article, :past, title: "Satu-satunya", past_published_at: 1.hour.ago, score: 50)
      only.update_columns(featured: true)

      get root_path
      expect(doc.css(".opini-feed .opini-card__title a").map(&:text)).to eq(["Satu-satunya"])
    end
  end

  describe "sidebar Kanal & Topik Aktif (T-06)" do
    before { allow(Settings::Opini).to receive(:ranking_widgets_min_articles).and_return(0) }

    it "hides channels with zero in both windows" do
      create(:article, :past, tags: slugs[2], past_published_at: 1.day.ago, score: 5)
      get root_path
      rows = doc.css(".opini-channels li")
      expect(rows.size).to eq(1)
      expect(rows.first.at_css("a")["href"]).to eq("/t/#{slugs[2]}")
    end

    it "keeps a channel that is active only in the 30-day window" do
      create(:article, :past, tags: slugs[3], past_published_at: 20.days.ago, score: 5)
      get root_path
      expect(doc.css(".opini-channels li a").pluck("href")).to eq(["/t/#{slugs[3]}"])
    end

    it "omits the widget when no channel has activity" do
      get root_path
      expect(doc.at_css(".opini-channels")).to be_nil
      expect(doc.at_css("#opini-channels-title")).to be_nil
    end
  end

  describe "empty channel page (UX-03a)" do
    it "renders the empty state with a write button and up to 4 other channels that have posts" do
      slugs.drop(1).first(6).each do |slug|
        create(:article, :past, tags: slug, past_published_at: 1.day.ago, score: 5)
      end

      get "/t/#{slugs.first}"
      expect(response).to have_http_status(:ok)
      empty = doc.at_css("#substories [data-opini-channel-empty]")
      expect(empty).to be_present
      expect(empty.at_css("h2").text).to eq(I18n.t("views.opini.channel_empty.title"))
      expect(empty.at_css("a.c-cta")["href"]).to eq("/new/#{slugs.first}")
      links = empty.css(".opini-channel-empty__list a").pluck("href")
      expect(links.size).to eq(4)
      expect(links).not_to include("/t/#{slugs.first}")
    end

    it "shows the empty state when the channel only has posts outside the feed window (blank listing)" do
      create(:article, :past, tags: slugs.first, past_published_at: 6.months.ago, score: 5)
      get "/t/#{slugs.first}"
      expect(doc.at_css("#substories [data-opini-channel-empty]")).to be_present
    end

    it "hides the older-posts block and page numbers while the channel is empty" do
      get "/t/#{slugs.first}"
      expect(response.body).not_to include("olderposts-header")
      expect(response.body).not_to include("olderposts-pagenumber")
    end

    it "capitalizes the guidelines heading" do
      Tag.find_by!(name: slugs.first).update!(rules_markdown: "Aturan kanal.")
      get "/t/#{slugs.first}"
      expect(response.body).to include(">#{I18n.t('views.tags.sidebar.guidelines')}<")
      expect(I18n.t("views.tags.sidebar.guidelines")).to eq("Panduan pengiriman tulisan")
    end

    it "does not change a channel that has posts" do
      create(:article, :past, title: "Tulisan Kanal", tags: slugs.first, past_published_at: 1.day.ago, score: 5)
      get "/t/#{slugs.first}"
      expect(response.body).to include("Tulisan Kanal")
      expect(response.body).not_to include("data-opini-channel-empty")
      expect(response.body).to include("olderposts-header")
    end

    it "does not render for non-channel tags or when the home flag is off" do
      create(:tag, name: "bebas", supported: true)
      get "/t/bebas"
      expect(response.body).not_to include("data-opini-channel-empty")

      allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(false)
      Rails.cache.clear
      get "/t/#{slugs.first}"
      expect(response.body).not_to include("data-opini-channel-empty")
    end

    it "renders the same empty state for signed-in users (no per-user data)" do
      sign_in create(:user)
      get "/t/#{slugs.first}"
      expect(doc.at_css("#substories [data-opini-channel-empty]")).to be_present
      expect(doc.css("[data-opini-channel-empty]").size).to eq(1)
    end
  end
end
