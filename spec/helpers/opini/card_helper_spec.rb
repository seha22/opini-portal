require "rails_helper"

RSpec.describe Opini::CardHelper do
  let(:story_class) { Struct.new(:published_at, :created_at, :reading_time, :title) }
  let(:story) { story_class.new(Time.current, Time.current, 0, "Judul") }

  describe "#opini_card_time" do
    it "uses a relative label within 24 hours" do
      story.published_at = 3.hours.ago
      result = I18n.with_locale(:id) { helper.opini_card_time(story) }
      expect(result[:label]).to eq("sekitar 3 jam lalu")
      expect(result[:iso]).to match(/\A\d{4}-\d\d-\d\dT/)
    end

    it "uses a short date after 24 hours" do
      story.published_at = Time.utc(2026, 12, 5, 8)
      result = I18n.with_locale(:id) { helper.opini_card_time(story, now: Time.utc(2026, 12, 20)) }
      expect(result[:label]).to eq("5 Des 2026")
    end

    it "is nil without any timestamp" do
      story.published_at = nil
      story.created_at = nil
      expect(helper.opini_card_time(story)).to be_nil
    end
  end

  describe "#opini_reading_minutes" do
    it "is at least one minute" do
      expect(helper.opini_reading_minutes(story)).to eq(1)
      story.reading_time = 7
      expect(helper.opini_reading_minutes(story)).to eq(7)
    end
  end

  describe "#opini_cover_fallback_style" do
    it "emits only validated hex colors" do
      expect(helper.opini_cover_fallback_style({ bg: "#1d4ed8", fg: "#ffffff" })).to include("#1d4ed8", "#ffffff")
      expect(helper.opini_cover_fallback_style({ bg: "red;background:url(x)", fg: "#fff" })).to be_nil
      expect(helper.opini_cover_fallback_style(nil)).to be_nil
    end
  end

  describe "#opini_card_variant" do
    it "falls back to list for unknown variants" do
      expect(helper.opini_card_variant("large")).to eq("large")
      expect(helper.opini_card_variant("zzz")).to eq("list")
    end
  end

  describe "#opini_cover_fallback_initial" do
    it "uses the channel initial, else the community name" do
      expect(helper.opini_cover_fallback_initial({ name: "ekonomi" }, story)).to eq("E")
      allow(helper).to receive(:community_name).and_return("Portal")
      expect(helper.opini_cover_fallback_initial(nil, story)).to eq("P")
    end
  end

  describe "card rendering" do
    let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }

    before do
      Rails.cache.clear
      slugs.each do |slug|
        create(:tag, name: slug, supported: true, bg_color_hex: "#112233", text_color_hex: "#ffffff")
      end
    end

    def render_card(article, variant)
      stories = ArticleDecorator.decorate_collection([Article.limited_column_select.find(article.id)])
      Nokogiri::HTML.fragment(helper.opini_render_cards(stories, variant: variant, numbered: variant == "compact"))
    end

    it "renders the list card with cover, badge, excerpt, author, counts and a single main link" do
      article = create(:article, tags: slugs.first, main_image: "https://example.test/c.jpg", score: 3)
      article.update_columns(description: "Cuplikan <b>aman</b>.", public_reactions_count: 4, comments_count: 2)
      card = render_card(article, "list").at_css("article.opini-card--list")
      img = card.at_css("img.opini-card__image")
      expect(img.attributes.keys).to include("width", "height", "alt", "loading")
      expect(img["loading"]).to eq("lazy")
      expect(card.at_css(".opini-card__badge")["href"]).to eq("/t/#{slugs.first}")
      expect(card.at_css(".opini-card__excerpt").text).to eq("Cuplikan aman.")
      expect(card.at_css(".opini-card__author").text).to include(article.user.name)
      expect(card.css("a.opini-card__link").size).to eq(1)
    end

    it "renders card stats as visible text (reactions and comments) without icons or sr-only duplicates" do
      article = create(:article, tags: slugs.first, score: 3)
      article.update_columns(public_reactions_count: 4, comments_count: 0)
      stats = render_card(article, "list").at_css(".opini-card__stats")
      key = Opini::Reactions.enabled? ? "opini.reactions.card.ratings" : "views.opini.card.reactions"
      expect(stats.text.squish).to eq("#{I18n.t(key, count: 4)} · #{I18n.t('views.opini.card.comments', count: 0)}")
      expect(stats.css("svg, .screen-reader-only")).to be_empty
    end

    it "renders a channel-colored fallback without a cover" do
      article = create(:article, tags: slugs.first, main_image: nil)
      card = render_card(article, "large").at_css("article.opini-card--large")
      expect(card.at_css("img.opini-card__image")).to be_nil
      fallback = card.at_css(".opini-card__fallback")
      expect(fallback["style"]).to include("#112233")
      expect(fallback["aria-hidden"]).to eq("true")
    end

    it "renders compact cards numbered, without excerpt or image" do
      article = create(:article, tags: slugs.first, main_image: "https://example.test/c.jpg")
      card = render_card(article, "compact").at_css("article.opini-card--compact")
      expect(card.at_css(".opini-card__rank").text).to eq("1")
      expect(card.at_css(".opini-card__excerpt")).to be_nil
      expect(card.at_css("img")).to be_nil
    end

    it "escapes titles" do
      article = create(:article, tags: slugs.first)
      article.update_columns(title: "<script>alert(1)</script>")
      stories = ArticleDecorator.decorate_collection([Article.limited_column_select.find(article.id)])
      html = helper.opini_render_cards(stories)
      expect(html).not_to include("<script>alert")
    end
  end
end
