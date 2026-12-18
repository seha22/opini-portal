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

    # Mekanika pagination diuji tanpa dedup hero (lihat describe ".feed_ids deduplication").
    before { allow(described_class).to receive(:displayed_ids).and_return(hero: [], resurfaced: []) }

    it "orders terbaru by published_at desc and reports has_next without a COUNT" do
      articles = Array.new(per + 1) { |i| create(:article, :past, past_published_at: (i + 1).hours.ago, score: 5) }

      first = described_class.feed_ids(filter: "terbaru", page: 1)
      expect(first[:ids]).to eq(articles.first(per).map(&:id))
      expect(first[:has_next]).to be(true)

      second = described_class.feed_ids(filter: "terbaru", page: 2)
      expect(second).to eq(ids: [articles.last.id], has_next: false)
    end

    # Sprint 1A: ambang beranda bersifat "score >= N"; nilai 0 (situs baru) tidak boleh menyaring tulisan score 0.
    it "shows score 0 articles in terbaru, newest first, when the thresholds are 0" do
      allow(Settings::UserExperience).to receive_messages(home_feed_minimum_score: 0, index_minimum_score: 0)
      older = create(:article, :past, past_published_at: 3.hours.ago, score: 0)
      newest = create(:article, :past, past_published_at: 1.hour.ago, score: 0)
      scored = create(:article, :past, past_published_at: 2.hours.ago, score: 1)

      expect(described_class.feed_ids(filter: "terbaru")[:ids]).to eq([newest.id, scored.id, older.id])
    end

    it "still filters score 0 articles when the admin threshold is 5 (>= semantics)" do
      allow(Settings::UserExperience).to receive_messages(home_feed_minimum_score: 5, index_minimum_score: 0)
      create(:article, :past, past_published_at: 1.hour.ago, score: 0)
      create(:article, :past, past_published_at: 2.hours.ago, score: 4)
      edge = create(:article, :past, past_published_at: 3.hours.ago, score: 5)

      expect(described_class.feed_ids(filter: "terbaru")[:ids]).to eq([edge.id])
    end

    it "paginates score 0 articles with a correct has_next" do
      allow(Settings::UserExperience).to receive_messages(home_feed_minimum_score: 0, index_minimum_score: 0)
      articles = Array.new(per + 1) { |i| create(:article, :past, past_published_at: (i + 1).hours.ago, score: 0) }

      first = described_class.feed_ids(filter: "terbaru", page: 1)
      expect(first).to eq(ids: articles.first(per).map(&:id), has_next: true)
      expect(described_class.feed_ids(filter: "terbaru", page: 2)).to eq(ids: [articles.last.id], has_next: false)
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

  describe ".feed_ids deduplication (UX3, UX-04a)" do
    let(:per) { Opini::Home::PER_PAGE }

    def featured(ago)
      create(:article, :past, past_published_at: ago, score: 5).tap { |a| a.update_columns(featured: true) }
    end

    it "removes hero articles from page 1 of terbaru and terpopuler but keeps the rest in order" do
      hero = featured(1.hour.ago)
      others = Array.new(3) { |i| create(:article, :past, past_published_at: (i + 2).hours.ago, score: 5) }

      expect(described_class.displayed_ids[:hero]).to eq([hero.id])
      expect(described_class.feed_ids(filter: "terbaru")[:ids]).to eq(others.map(&:id))
      expect(described_class.feed_ids(filter: "terpopuler")[:ids]).not_to include(hero.id)
    end

    it "shows the 4 non-hero articles of 8 score 0 articles when 4 are in the hero (Sprint 1A)" do
      allow(Settings::UserExperience).to receive_messages(home_feed_minimum_score: 0, index_minimum_score: 0)
      articles = Array.new(8) { |i| create(:article, :past, past_published_at: (i + 1).hours.ago, score: 0) }
      allow(described_class).to receive(:displayed_ids)
        .and_return(hero: articles.first(4).map(&:id), resurfaced: [])

      result = described_class.feed_ids(filter: "terbaru")
      expect(result[:ids]).to eq(articles.last(4).map(&:id))
      expect(result[:has_next]).to be(false)
    end

    it "does not dedupe the pilihan tab or page 2, so page 2 keeps its offset without gaps" do
      hero = featured(1.hour.ago)
      articles = Array.new(per + 1) { |i| create(:article, :past, past_published_at: (i + 2).hours.ago, score: 5) }

      expect(described_class.feed_ids(filter: "pilihan")[:ids]).to eq([hero.id])
      page1 = described_class.feed_ids(filter: "terbaru", page: 1)
      page2 = described_class.feed_ids(filter: "terbaru", page: 2)
      expect(page1[:ids]).not_to include(hero.id)
      expect(page1[:has_next]).to be(true)
      # Mentah: halaman 1 = hero + (per-1) artikel; halaman 2 (offset per) = 2 artikel terakhir. Tanpa celah.
      expect(page2[:ids]).to eq(articles.last(2).map(&:id))
      expect(page1[:ids] + page2[:ids]).to eq(articles.map(&:id))
    end

    it "keeps the unreduced list when removing hero articles would empty page 1 (small site)" do
      only = featured(1.hour.ago)
      expect(described_class.feed_ids(filter: "terbaru")[:ids]).to eq([only.id])
    end

    it "also removes resurfaced articles (curation on)" do
      featured(1.hour.ago)
      resurfaced = create(:article, :past, past_published_at: 2.hours.ago, score: 5)
      keep = create(:article, :past, past_published_at: 3.hours.ago, score: 5)
      allow(described_class).to receive(:resurfaced_ids).and_return([resurfaced.id])

      expect(described_class.feed_ids(filter: "terbaru")[:ids]).to eq([keep.id])
    end

    it "uses curated headline articles as hero when curation is on" do
      headline = create(:article, :past, past_published_at: 5.hours.ago, score: 5)
      pick = featured(1.hour.ago)
      allow(Opini::Curation).to receive_messages(enabled?: true, headline_ids: [headline.id], cache_token: "",
                                                 resurfaced_ids: [])
      allow(Opini::Curation).to receive(:clear_stale_headlines!)

      expect(described_class.displayed_ids[:hero]).to eq([headline.id, pick.id])
      # situs kecil: tanpa pengurangan
      expect(described_class.feed_ids(filter: "terbaru")[:ids]).to eq([pick.id, headline.id])
    end

    it "removes hero articles from the popular sidebar and still returns up to the limit" do
      top = create(:article, :past, past_published_at: 1.day.ago, score: 90)
      top.update_columns(featured: true)
      rest = Array.new(3) { |i| create(:article, :past, past_published_at: 2.days.ago, score: 40 - i) }

      ids = described_class.popular_week_ids(limit: 2)
      expect(ids).to eq(rest.first(2).map(&:id))
      expect(ids).not_to include(top.id)
    end
  end

  describe ".featured_any?" do
    it "is false without featured articles and true once one is published" do
      expect(described_class.featured_any?).to be(false)
      Rails.cache.clear
      create(:article, :past, past_published_at: 1.day.ago, score: 5).update_columns(featured: true)
      expect(described_class.featured_any?).to be(true)
    end
  end

  describe ".channel_empty? and .other_channels (UX3, UX-03a)" do
    let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }

    it "detects a channel without published articles" do
      empty = Tag.find_by!(name: slugs[0])
      filled = Tag.find_by!(name: slugs[1])
      create(:article, :past, tags: slugs[1], past_published_at: 1.day.ago, score: 5)

      expect(described_class.channel_empty?(empty)).to be(true)
      expect(described_class.channel_empty?(filled)).to be(false)
    end

    it "lists at most 4 other channels that have articles, never the current one" do
      slugs.first(6).each { |slug| create(:article, :past, tags: slug, past_published_at: 1.day.ago, score: 5) }

      others = described_class.other_channels(except: slugs[0])
      expect(others.size).to eq(4)
      expect(others.map(&:first)).not_to include(slugs[0])
      expect(others.first.last).to be_present
    end

    it "is empty when no other channel has articles" do
      expect(described_class.other_channels(except: slugs[0])).to eq([])
    end
  end

  describe ".popular_week_ids" do
    before { allow(described_class).to receive(:displayed_ids).and_return(hero: [], resurfaced: []) }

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

  # Fork Opini Portal (OD-19)
  describe "OD-19 section queries" do
    let(:channel) { Opini::Setup::CHANNELS.first[:slug] }
    let(:other) { Opini::Setup::CHANNELS.second[:slug] }

    # Hero otomatis memakai artikel yang sama; isolasi dari hero kecuali spec yang menguji pengecualiannya.
    before { allow(described_class).to receive(:displayed_ids).and_return({ hero: [], resurfaced: [] }) }

    def article(tags:, ago: 1.day, score: 5, featured: false)
      create(:article, :past, tags: tags, past_published_at: ago.ago, score: score).tap do |a|
        a.update_columns(featured: true) if featured
      end
    end

    describe ".channel_block_ids" do
      it "returns newest tagged published articles, excluding hero ids and low scores" do
        old = article(tags: channel, ago: 3.days)
        fresh = article(tags: channel, ago: 1.day)
        article(tags: other)
        article(tags: channel, score: -50)

        expect(described_class.channel_block_ids(channel)).to eq([fresh.id, old.id])
        allow(described_class).to receive(:displayed_ids).and_return({ hero: [fresh.id], resurfaced: [] })
        expect(described_class.channel_block_ids(channel)).to eq([old.id])
      end

      it "limits the block" do
        6.times { |i| article(tags: channel, ago: (i + 1).hours) }
        expect(described_class.channel_block_ids(channel, limit: 4).size).to eq(4)
      end
    end

    describe ".popular_grid_ids" do
      it "ranks the week by score" do
        low = article(tags: channel, score: 3)
        high = article(tags: channel, score: 30)
        expect(described_class.popular_grid_ids).to eq([high.id, low.id])
      end

      it "tops up with the month when fewer than three weekly articles exist" do
        week = article(tags: channel, ago: 1.day, score: 5)
        older = article(tags: channel, ago: 20.days, score: 50)
        older2 = article(tags: channel, ago: 15.days, score: 40)
        expect(described_class.popular_grid_ids).to contain_exactly(week.id, older.id, older2.id)
      end

      it "caps at six" do
        8.times { |i| article(tags: channel, score: 10 + i) }
        expect(described_class.popular_grid_ids.size).to eq(6)
      end
    end

    describe ".picks_ids" do
      it "takes the newest featured article per official channel, newest first, max six" do
        a1 = article(tags: channel, ago: 5.hours, featured: true)
        article(tags: channel, ago: 9.hours, featured: true)
        a2 = article(tags: other, ago: 2.hours, featured: true)
        article(tags: "bebas", ago: 1.hour, featured: true)
        article(tags: channel, ago: 1.hour)

        expect(described_class.picks_ids).to eq([a2.id, a1.id])
      end

      it "is empty without featured articles and skips hero articles" do
        article(tags: channel)
        expect(described_class.picks_ids).to eq([])
        hero = article(tags: channel, featured: true)
        allow(described_class).to receive(:displayed_ids).and_return({ hero: [hero.id], resurfaced: [] })
        expect(described_class.picks_ids).to eq([])
      end
    end

    describe ".tags_by_slugs and .topic_tags" do
      it "keeps slug order and skips unknown tags" do
        create(:tag, name: "satu")
        create(:tag, name: "dua")
        expect(described_class.tags_by_slugs(%w[dua hilang satu]).map(&:name)).to eq(%w[dua satu])
      end

      it "uses configured topic tags, else supported non-channel tags by hotness" do
        create(:tag, name: "panas", supported: true, hotness_score: 10)
        create(:tag, name: "dingin", supported: true, hotness_score: 1)
        create(:tag, name: "tersembunyi", supported: false, hotness_score: 99)
        expect(described_class.topic_tags(slugs: []).map(&:name)).to eq(%w[panas dingin])
        expect(described_class.topic_tags(slugs: %w[tersembunyi]).map(&:name)).to eq(%w[tersembunyi])
      end
    end

    describe ".poll_article_id (OD-19 Fase 2)" do
      def poll_for(article, type: :single_choice, options: %w[Ya Tidak])
        create(:poll, article: article, type_of: type, poll_options_input_array: options)
      end

      def published(ago: 1.day, score: 5)
        create(:article, :past, past_published_at: ago.ago, score: score)
      end

      it "returns [article_id, poll_id] of the newest published article with a choice poll" do
        old = published(ago: 3.days)
        newer = published(ago: 1.day)
        poll_for(old)
        poll = poll_for(newer, type: :multiple_choice, options: %w[A B C])
        expect(described_class.poll_article_id).to eq([newer.id, poll.id])
      end

      it "ignores scale, text_input, one-option, low score, unpublished and survey polls" do
        poll_for(published, type: :scale)
        create(:poll, article: published, type_of: :text_input, poll_options_input_array: nil)
        poll_for(published).poll_options.last.delete # tersisa satu opsi
        poll_for(published(score: -100))
        poll_for(create(:article, published: false, published_at: nil))
        poll_for(published).update_columns(article_id: nil, survey_id: create(:survey).id)
        expect(described_class.poll_article_id).to be_nil
      end

      it "caches only a small tuple" do
        article = published
        poll = poll_for(article)
        store = ActiveSupport::Cache::MemoryStore.new
        allow(Rails).to receive(:cache).and_return(store)
        expect(described_class.poll_article_id).to eq([article.id, poll.id])
        expect(described_class.poll_article_id).to eq([article.id, poll.id])
      end
    end

    describe ".active_survey_id (OD-22)" do
      def survey_with_poll(**attrs)
        survey = create(:survey, **attrs)
        create(:poll, article: nil, survey: survey)
        survey
      end

      it "returns the id of the newest active survey with a slug and at least one poll" do
        survey_with_poll.update_columns(created_at: 2.days.ago)
        newest = survey_with_poll
        expect(described_class.active_survey_id).to eq(newest.id)
      end

      it "breaks created_at ties by id" do
        time = 1.day.ago
        survey_with_poll.update_columns(created_at: time)
        later = survey_with_poll
        later.update_columns(created_at: time)
        expect(described_class.active_survey_id).to eq(later.id)
      end

      it "ignores inactive, slugless and poll-less surveys" do
        survey_with_poll(active: false)
        survey_with_poll.update_columns(slug: nil)
        survey_with_poll.update_columns(slug: "")
        create(:survey)
        expect(described_class.active_survey_id).to be_nil
      end

      it "caches the empty result as false and still returns nil" do
        store = ActiveSupport::Cache::MemoryStore.new
        allow(Rails).to receive(:cache).and_return(store)
        expect(described_class.active_survey_id).to be_nil
        expect(store.read(Opini::Home.cache_key("active-survey"))).to be(false)
        survey_with_poll # tidak terlihat sampai TTL habis
        expect(described_class.active_survey_id).to be_nil
      end

      it "caches only the small id" do
        survey = survey_with_poll
        store = ActiveSupport::Cache::MemoryStore.new
        allow(Rails).to receive(:cache).and_return(store)
        expect(described_class.active_survey_id).to eq(survey.id)
        expect(store.read(Opini::Home.cache_key("active-survey"))).to eq(survey.id)
      end
    end
  end
end
