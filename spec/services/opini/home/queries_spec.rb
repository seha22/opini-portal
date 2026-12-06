require "rails_helper"

RSpec.describe Opini::Home::Queries do
  before do
    Opini::Setup.call(io: StringIO.new)
    FeatureFlag.disable(:opini_editor) # setup menyalakannya (kanal wajib); spec ini membuat artikel tanpa kanal
    Rails.cache.clear
  end

  describe ".trending_tags" do
    let(:channel) { Opini::Setup::CHANNELS.first[:slug] }

    def names
      described_class.trending_tags.map(&:first)
    end

    it "ranks non-channel tags by recent article count and excludes channels" do
      create(:article, :past, tags: "alpha, beta, #{channel}", past_published_at: 1.day.ago, score: 5)
      create(:article, :past, tags: "alpha, gamma", past_published_at: 2.days.ago, score: 5)
      create(:article, :past, tags: "alpha, beta", past_published_at: 3.days.ago, score: 5)
      create(:article, :past, tags: "delta", past_published_at: 4.days.ago, score: 5)

      expect(names.first(2)).to eq(%w[alpha beta])
      expect(names).to include("gamma", "delta")
      expect(names).not_to include(channel)
    end

    it "ignores articles older than 7 days and low-score articles when counting" do
      create(:article, :past, tags: "lawas", past_published_at: 10.days.ago, score: 5)
      create(:article, :past, tags: "buruk", past_published_at: 1.day.ago, score: -50)
      create(:article, :past, tags: "baru", past_published_at: 1.day.ago, score: 5)

      expect(names.first).to eq("baru")
    end

    it "returns [name, pretty_name] pairs" do
      create(:tag, name: "pemilu", pretty_name: "Pemilu 2029", supported: true)
      create(:article, :past, tags: "pemilu", past_published_at: 1.day.ago, score: 5)

      expect(described_class.trending_tags).to include(["pemilu", "Pemilu 2029"])
    end

    it "tops up with the hottest tags when fewer than 3 are trending" do
      hot = create(:tag, name: "panas")
      hot.update_columns(taggings_count: 5, hotness_score: 100)
      create(:article, :past, tags: "baru", past_published_at: 1.day.ago, score: 5)

      expect(names).to include("baru", "panas")
    end

    it "respects the limit" do
      %w[a1 a2 a3 a4].each { |tag| create(:article, :past, tags: tag, past_published_at: 1.day.ago, score: 5) }
      expect(described_class.trending_tags(limit: 2).size).to eq(2)
    end

    it "returns an empty list when nothing is available" do
      expect(described_class.trending_tags).to eq([])
    end

    it "serves the second call from the cache without querying taggings" do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      create(:article, :past, tags: "alpha", past_published_at: 1.day.ago, score: 5)
      described_class.trending_tags

      statements = []
      callback = lambda do |*args|
        sql = args.last[:sql]
        statements << sql if sql.match?(/taggings/i)
      end
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { described_class.trending_tags }
      expect(statements).to be_empty
    end
  end

  describe ".hero_ids" do
    def featured(published_ago:, image: true, **attrs)
      article = create(:article, :past, past_published_at: published_ago, score: 5, **attrs)
      article.update_columns(featured: true, main_image: image ? "https://example.com/a.jpg" : nil)
      article
    end

    it "picks the newest featured article with an image as headline and the rest as picks" do
      older_with_image = featured(published_ago: 3.days.ago)
      newer_no_image = featured(published_ago: 1.day.ago, image: false)
      middle = featured(published_ago: 2.days.ago)

      result = described_class.hero_ids
      expect(result).to eq(headline: middle.id, picks: [newer_no_image.id, older_with_image.id], fallback: false)
    end

    it "uses the newest featured article as headline when none has an image" do
      older = featured(published_ago: 3.days.ago, image: false)
      newer = featured(published_ago: 1.day.ago, image: false)

      expect(described_class.hero_ids).to eq(headline: newer.id, picks: [older.id], fallback: false)
    end

    it "limits picks to 4" do
      6.times { |i| featured(published_ago: (i + 1).days.ago) }
      expect(described_class.hero_ids[:picks].size).to eq(4)
    end

    it "ignores unpublished and low-score featured articles" do
      featured(published_ago: 1.day.ago).update_columns(published: false)
      featured(published_ago: 1.day.ago).update_columns(score: -50)
      expect(described_class.hero_ids[:fallback]).not_to be(false)
    end

    it "falls back to this week's most popular articles when nothing is featured" do
      top = create(:article, :past, past_published_at: 1.day.ago, score: 50)
      other = create(:article, :past, past_published_at: 2.days.ago, score: 10)
      create(:article, :past, past_published_at: 20.days.ago, score: 99)

      expect(described_class.hero_ids).to eq(headline: top.id, picks: [other.id], fallback: true)
    end

    it "returns an empty hash when there are no articles" do
      expect(described_class.hero_ids).to eq({})
    end
  end

  describe ".feed_ids" do
    let(:per) { Opini::Home::PER_PAGE }

    it "orders terbaru by published_at desc and reports has_next without a COUNT" do
      articles = Array.new(per + 1) { |i| create(:article, :past, past_published_at: (i + 1).hours.ago, score: 5) }

      first = described_class.feed_ids(filter: "terbaru", page: 1)
      expect(first[:ids]).to eq(articles.first(per).map(&:id))
      expect(first[:has_next]).to be(true)

      second = described_class.feed_ids(filter: "terbaru", page: 2)
      expect(second).to eq(ids: [articles.last.id], has_next: false)
    end

    it "limits terpopuler to the last 7 days ordered by score" do
      low = create(:article, :past, past_published_at: 1.day.ago, score: 5)
      high = create(:article, :past, past_published_at: 2.days.ago, score: 40)
      create(:article, :past, past_published_at: 10.days.ago, score: 90)

      expect(described_class.feed_ids(filter: "terpopuler")[:ids]).to eq([high.id, low.id])
    end

    Opini::Home::FILTERS.each do |filter|
      it "returns consecutive, non-overlapping #{filter} pages when scores and dates tie" do
        titles_count = per + 2
        published_at = 1.day.ago
        articles = create_list(:article, titles_count, :past, past_published_at: published_at, score: 5)
        Article.where(id: articles.map(&:id)).update_all(featured: true)
        expected_ids = articles.map(&:id).reverse

        first = described_class.feed_ids(filter: filter, page: 1)
        second = described_class.feed_ids(filter: filter, page: 2)
        expect(first).to eq(ids: expected_ids.first(per), has_next: true)
        expect(second).to eq(ids: expected_ids.drop(per), has_next: false)
        expect(first[:ids] & second[:ids]).to be_empty
      end
    end

    it "limits pilihan to featured articles" do
      plain = create(:article, :past, past_published_at: 1.day.ago, score: 5)
      pick = create(:article, :past, past_published_at: 2.days.ago, score: 5)
      pick.update_columns(featured: true)

      ids = described_class.feed_ids(filter: "pilihan")[:ids]
      expect(ids).to eq([pick.id])
      expect(ids).not_to include(plain.id)
    end

    it "treats an unknown filter as terbaru and clamps the page" do
      article = create(:article, :past, past_published_at: 1.day.ago, score: 5)
      expect(described_class.feed_ids(filter: "xyz")[:ids]).to eq([article.id])
      expect(described_class.feed_ids(filter: "terbaru", page: 999)).to eq(ids: [], has_next: false)
    end

    it "serves the second call from the cache without querying articles" do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      create(:article, :past, past_published_at: 1.day.ago, score: 5)
      described_class.feed_ids(filter: "terbaru")

      statements = []
      callback = ->(*args) { statements << args.last[:sql] if args.last[:sql].match?(/FROM "articles"/i) }
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
        described_class.feed_ids(filter: "terbaru")
      end
      expect(statements).to be_empty
    end
  end

  describe ".popular_week_ids" do
    it "returns the top articles of the last 7 days by score, capped by the limit" do
      low = create(:article, :past, past_published_at: 1.day.ago, score: 5)
      high = create(:article, :past, past_published_at: 3.days.ago, score: 40)
      create(:article, :past, past_published_at: 10.days.ago, score: 99)
      create(:article, :past, past_published_at: 1.day.ago, score: 1)

      expect(described_class.popular_week_ids).to eq([high.id, low.id, Article.last.id])
      expect(described_class.popular_week_ids(limit: 1)).to eq([high.id])
    end

    it "is empty without articles" do
      expect(described_class.popular_week_ids).to eq([])
    end
  end

  describe ".channel_activity" do
    let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }

    it "lists every channel with 7-day and 30-day counts, busiest first" do
      create(:article, :past, tags: slugs[2], past_published_at: 1.day.ago, score: 5)
      create(:article, :past, tags: slugs[2], past_published_at: 20.days.ago, score: 5)
      create(:article, :past, tags: slugs[5], past_published_at: 2.days.ago, score: 5)
      create(:article, :past, tags: slugs[5], past_published_at: 3.days.ago, score: 5)
      create(:article, :past, tags: slugs[5], past_published_at: 60.days.ago, score: 5)
      create(:article, :past, tags: slugs[2], past_published_at: 1.day.ago, score: -50)

      rows = described_class.channel_activity
      expect(rows.size).to eq(slugs.size)
      expect(rows.first(2).map { |name, _label, week, month| [name, week, month] })
        .to eq([[slugs[5], 2, 2], [slugs[2], 1, 2]])
      expect(rows.drop(2).map(&:first)).to eq(slugs - [slugs[5], slugs[2]])
      expect(rows.last[2..]).to eq([0, 0])
    end

    it "ignores non-channel tags" do
      create(:article, :past, tags: "bukankanal", past_published_at: 1.day.ago, score: 5)
      expect(described_class.channel_activity.sum { |row| row[2] }).to eq(0)
    end
  end

  describe ".active_authors" do
    it "ranks authors by 30-day output with their latest article" do
      busy = create(:user)
      other = create(:user)
      create(:article, :past, user: busy, past_published_at: 5.days.ago, score: 5)
      newest = create(:article, :past, user: busy, past_published_at: 1.day.ago, score: 5)
      create(:article, :past, user: other, past_published_at: 2.days.ago, score: 5)
      create(:article, :past, user: other, past_published_at: 90.days.ago, score: 5)

      result = described_class.active_authors
      expect(result.map { |row| [row[:user].id, row[:count]] }).to eq([[busy.id, 2], [other.id, 1]])
      expect(result.first[:article].id).to eq(newest.id)
    end

    it "skips suspended authors and fills up to the limit from the remaining ones" do
      suspended = create(:user)
      suspended.add_role(:suspended)
      create(:article, :past, user: suspended, past_published_at: 1.day.ago, score: 5)
      create(:article, :past, user: suspended, past_published_at: 2.days.ago, score: 5)
      good = create(:user)
      create(:article, :past, user: good, past_published_at: 1.day.ago, score: 5)

      expect(described_class.active_authors(limit: 1).map { |row| row[:user].id }).to eq([good.id])
    end

    it "is empty without articles" do
      expect(described_class.active_authors).to eq([])
    end
  end

  describe "sidebar caching" do
    it "serves the second call without re-running the ranking queries (only ID-based record loads remain)" do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      create(:article, :past, tags: Opini::Setup::CHANNELS.first[:slug], past_published_at: 1.day.ago, score: 5)
      calls = lambda {
        described_class.popular_week_ids
        described_class.channel_activity
        described_class.active_authors
      }
      calls.call

      statements = []
      callback = lambda { |*args|
        sql = args.last[:sql]
        statements << sql if sql.match?(/taggings|GROUP BY|DISTINCT ON|ORDER BY "articles"\."score"/i)
      }
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { calls.call }
      expect(statements).to be_empty
    end
  end
end
