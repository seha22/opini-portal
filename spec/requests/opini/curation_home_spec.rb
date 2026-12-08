require "rails_helper"

# Fork Opini Portal (F8): hero Artikel Utama, blok Diangkat Kembali, dan badge kurasi di kartu/halaman baca.
RSpec.describe "Opini visible curation" do
  let(:staff) { create(:user, :super_admin) }
  let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }

  # Beberapa flag distub sekaligus: stub umum terbaru akan menimpa stub `with` sebelumnya.
  let(:stubbed_flags) { {} }

  def flag(name, enabled)
    stubbed_flags[name] = enabled
    allow(FeatureFlag).to receive(:enabled?).and_wrap_original do |original, flag_name, *args|
      stubbed_flags.fetch(flag_name) { original.call(flag_name, *args) }
    end
  end

  def doc
    Nokogiri::HTML(response.body)
  end

  def featured_article(published_ago: 1.day, **attrs)
    article = create(:article, :past, past_published_at: published_ago.ago, score: 5, **attrs)
    article.update_columns(featured: true)
    article
  end

  def labels_in(node)
    node.css("[data-curation-label]").pluck("data-curation-label")
  end

  before do
    Rails.cache.clear
    slugs.each { |slug| create(:tag, name: slug, supported: true) }
    flag(:opini_home, true)
  end

  after { FeatureFlag.remove(Opini::Curation::FLAG) if FeatureFlag.exist?(Opini::Curation::FLAG) }

  context "when the opini_curation flag is off" do
    before { flag(Opini::Curation::FLAG, false) }

    it "keeps the F2 hero, shows no new badge and no resurfaced block even with curation rows" do
      picked = featured_article(title: "Pilihan Lama", published_ago: 3.days)
      newer = featured_article(title: "Pilihan Baru", published_ago: 1.day)
      old = create(:article, score: 5, title: "Tulisan Lawas")
      old.update_columns(published_at: 50.days.ago)
      Opini::ArticleCuration.create!(article: picked, headline_at: Time.current)
      Opini::ArticleCuration.create!(article: old, resurfaced_at: Time.current)

      get root_path
      expect(doc.at_css(".opini-hero .opini-card--large .opini-card__title a").text).to eq(newer.title)
      expect(doc.at_css(".opini-hero__label").text).to eq(I18n.t("views.opini.hero.label_featured"))
      expect(response.body).not_to include("data-curation-label")
      expect(response.body).not_to include("opini-resurfaced")
    end

    it "shows no badge on the article page" do
      flag(:opini_article, true)
      article = featured_article(tags: slugs.first)
      get article.path
      expect(response.body).not_to include("data-curation-label")
    end
  end

  context "when the opini_curation flag is on" do
    before { FeatureFlag.enable(Opini::Curation::FLAG) }

    it "uses the newest Artikel Utama as headline and other Utama as picks" do
      older = featured_article(title: "Utama Lama", published_ago: 2.days)
      newest = featured_article(title: "Utama Baru", published_ago: 3.days)
      plain_pick = featured_article(title: "Hanya Pilihan", published_ago: 1.day)
      Opini::Curation.headline!(staff, older)
      Opini::Curation.headline!(staff, newest)

      get root_path
      expect(doc.at_css(".opini-hero .opini-card--large .opini-card__title a").text).to eq(newest.title)
      expect(doc.at_css(".opini-hero__label").text).to eq(I18n.t("opini.curation.hero.label_headline"))
      picks = doc.css(".opini-hero__pick .opini-pick__title a").map(&:text)
      expect(picks).to eq([older.title, plain_pick.title])
      expect(labels_in(doc.at_css(".opini-hero .opini-card--large"))).to eq(["headline"])
      expect(labels_in(doc.css(".opini-hero__pick")[0])).to eq(["headline"])
      expect(labels_in(doc.css(".opini-hero__pick")[1])).to eq(["featured"])
    end

    it "falls back to the F2 hero when there is no Artikel Utama" do
      featured = featured_article(title: "Pilihan Saja")
      get root_path
      expect(doc.at_css(".opini-hero .opini-card--large .opini-card__title a").text).to eq(featured.title)
      expect(doc.at_css(".opini-hero__label").text).to eq(I18n.t("views.opini.hero.label_featured"))
      expect(labels_in(doc.at_css(".opini-hero .opini-card--large"))).to eq(["featured"])
    end

    it "refreshes the hero when curation changes (cache key follows the curation version)" do
      Rails.cache = ActiveSupport::Cache::MemoryStore.new
      first = featured_article(title: "Utama Pertama", published_ago: 3.days)
      second = featured_article(title: "Utama Kedua", published_ago: 2.days)
      Opini::Curation.headline!(staff, first)
      get root_path
      expect(doc.at_css(".opini-hero .opini-card__title a").text).to eq(first.title)

      Opini::Curation.headline!(staff, second)
      get root_path
      expect(doc.at_css(".opini-hero .opini-card__title a").text).to eq(second.title)
    ensure
      Rails.cache = ActiveSupport::Cache::NullStore.new
    end

    it "shows the Diangkat Kembali block only when something is resurfaced, with at most 4 cards" do
      get root_path
      expect(response.body).not_to include("opini-resurfaced")

      old = Array.new(5) do |index|
        item = create(:article, score: 5, title: "Lawas #{index}")
        item.update_columns(published_at: 50.days.ago)
        item
      end
      old.each { |item| Opini::Curation.resurface!(staff, item) }
      get root_path
      block = doc.at_css("[data-opini-resurfaced]")
      expect(block).to be_present
      expect(block.at_css("h2").text).to eq(I18n.t("opini.curation.resurfaced.heading"))
      expect(block.css(".opini-card").size).to eq(Opini::Curation::RESURFACE_DISPLAY)
      expect(labels_in(block).uniq).to include("resurfaced")
      expect(block.css(".opini-card__title a").map(&:text)).not_to include(old.first.title)

      Opini::Curation.unresurface!(staff, old.last)
      expect(Opini::ArticleCuration.active_resurfaced.count).to eq(4)
    end

    it "does not alter the published_at of a resurfaced post" do
      old = create(:article, score: 5).tap { |item| item.update_columns(published_at: 50.days.ago) }
      published_at = old.reload.published_at
      Opini::Curation.resurface!(staff, old)
      expect(old.reload.published_at).to be_within(1.second).of(published_at)
    end

    it "badges feed cards with Utama taking priority over Pilihan" do
      headline = featured_article(title: "Kartu Utama", published_ago: 1.hour)
      featured_article(title: "Kartu Pilihan", published_ago: 2.hours)
      Opini::Curation.headline!(staff, headline)
      get root_path, params: { filter: "terbaru" }
      cards = doc.css(".opini-feed .opini-card").to_h do |card|
        [card.at_css(".opini-card__title a").text, labels_in(card)]
      end
      expect(cards["Kartu Utama"]).to eq(["headline"])
      expect(cards["Kartu Pilihan"]).to eq(["featured"])
    end

    it "shows the badge in the article page kicker" do
      flag(:opini_article, true)
      article = featured_article(tags: slugs.first)
      Opini::Curation.headline!(staff, article)
      article.update_columns(published_at: 40.days.ago)
      Opini::Curation.resurface!(staff, article)

      get article.path
      kicker = doc.at_css(".opini-kicker")
      expect(labels_in(kicker)).to eq(%w[headline resurfaced])
      expect(kicker.text).to include(I18n.t("opini.curation.labels.headline"),
                                     I18n.t("opini.curation.labels.resurfaced"))
    end
  end
end
