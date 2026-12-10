require "rails_helper"

# Fork Opini Portal (F9): label reaksi Indonesia + query widget "Nilai Tertinggi".
RSpec.describe Opini::Reactions do
  before { Rails.cache.clear }

  around { |example| I18n.with_locale(:id) { example.run } }

  after { FeatureFlag.remove(described_class::FLAG) if FeatureFlag.exist?(described_class::FLAG) }

  def recent_article(**attrs)
    create(:article, score: 5, **attrs)
  end

  def rate(article, category: "like", ago: 1.hour)
    reaction = create(:reaction, reactable: article, category: category, user: create(:user))
    reaction.update_columns(created_at: ago.ago)
    reaction
  end

  describe "label mapping" do
    it "keeps the original Forem names when the flag is off" do
      expect(ReactionCategory[:like].name).to eq("Like")
      expect(ReactionCategory[:fire].as_json[:name]).to eq("Fire")
      expect(described_class.display_name(:like)).to be_nil
      expect(described_class.cache_token).to eq("")
    end

    it "maps the five public slugs to Indonesian labels when the flag is on, leaving slugs untouched" do
      FeatureFlag.enable(described_class::FLAG)
      names = ReactionCategory.for_view.to_h { |category| [category.slug, category.name] }
      expect(names).to eq(fire: "Aktual", unicorn: "Inspiratif", like: "Bermanfaat",
                          raised_hands: "Menarik", exploding_head: "Unik")
      expect(ReactionCategory[:like].as_json).to include(slug: :like, name: "Bermanfaat")
      expect(described_class.cache_token).to eq("r2-id")
    end

    it "orders the drawer Aktual, Inspiratif, Bermanfaat, Menarik, Unik without touching config positions" do
      FeatureFlag.enable(described_class::FLAG)
      expect(ReactionCategory.for_view.map(&:slug)).to eq(%i[fire unicorn like raised_hands exploding_head])
      FeatureFlag.disable(described_class::FLAG)
      expect(ReactionCategory[:like].position).to eq(1)
    end

    it "keeps the stock order and icons when the flag is off" do
      expect(ReactionCategory.for_view.map(&:slug)).to eq(%i[like unicorn exploding_head raised_hands fire])
      expect(ReactionCategory[:like].icon).to eq("sparkle-heart")
      expect(described_class.display_icon(:like)).to be_nil
    end

    it "swaps the heart icon of Bermanfaat for a non-heart icon when the flag is on" do
      FeatureFlag.enable(described_class::FLAG)
      icons = ReactionCategory.for_view.to_h { |category| [category.slug, category.icon] }
      expect(icons[:like]).to eq("opini/reaction-bermanfaat")
      expect(icons.values.join).not_to include("heart")
      expect(ReactionCategory[:readinglist].icon).to eq("save")
    end

    it "does not rename unmapped or privileged categories" do
      FeatureFlag.enable(described_class::FLAG)
      expect(ReactionCategory[:vomit].name).to eq("Vomit")
      expect(ReactionCategory[:readinglist].name).to eq("Readinglist")
    end

    it "follows the locale" do
      FeatureFlag.enable(described_class::FLAG)
      I18n.with_locale(:en) do
        expect(ReactionCategory.for_view.map(&:name)).to eq(%w[Timely Inspiring Useful Interesting Unique])
      end
    end
  end

  describe ".top_rated_ids" do
    before { FeatureFlag.enable(described_class::FLAG) }

    it "is empty when the flag is off" do
      FeatureFlag.disable(described_class::FLAG)
      rate(recent_article)
      expect(described_class.top_rated_ids).to eq([])
    end

    it "orders by public ratings given in the last 24 hours" do
      few = recent_article
      many = recent_article
      rate(few)
      2.times { rate(many) }
      expect(described_class.top_rated_ids).to eq([many.id, few.id])
    end

    it "counts several categories from different readers but ignores reactions older than 24 hours" do
      article = recent_article
      other = recent_article
      rate(article, category: "fire")
      rate(article, category: "unicorn")
      rate(other)
      3.times { rate(other, ago: 30.hours) }
      expect(described_class.top_rated_ids).to eq([article.id, other.id])
    end

    it "ignores readinglist and privileged reactions" do
      article = recent_article
      rate(article, category: "readinglist")
      rate(article, category: "thumbsup")
      expect(described_class.top_rated_ids).to eq([])
    end

    it "only includes articles published within the last 7 days" do
      old = recent_article
      old.update_columns(published_at: 8.days.ago)
      fresh = recent_article
      rate(old)
      rate(fresh)
      expect(described_class.top_rated_ids).to eq([fresh.id])
    end

    it "excludes unpublished, spam-scored and scheduled articles" do
      draft = recent_article
      spam = recent_article
      scheduled = recent_article
      [draft, spam, scheduled].each { |item| rate(item) }
      draft.update_columns(published: false)
      spam.update_columns(score: -100)
      scheduled.update_columns(published_at: 2.days.from_now)
      expect(described_class.top_rated_ids).to eq([])
    end

    it "limits to five articles" do
      6.times { rate(recent_article) }
      expect(described_class.top_rated_ids.size).to eq(5)
    end

    it "runs a single aggregate query without per-article lookups" do
      3.times { rate(recent_article) }
      Rails.cache.clear
      queries = []
      callback = ->(*, payload) { queries << payload[:sql] unless payload[:name] == "SCHEMA" }
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { described_class.top_rated_ids }
      expect(queries.grep(/reactions/).size).to eq(1)
    end
  end
end
