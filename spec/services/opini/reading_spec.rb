require "rails_helper"

RSpec.describe Opini::Reading do
  let(:author) { create(:user) }

  def publish(tags:, user: create(:user), score: 10, **attrs)
    create(:article, user: user, tags: tags, score: score, published: true, published_at: Time.current, **attrs)
  end

  before do
    # Cache dites memakai null store secara default; aktifkan agar kunci cache ikut teruji.
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    Opini::Setup::CHANNELS.each { |channel| create(:tag, name: channel[:slug], supported: true) }
  end

  describe ".enabled?" do
    it "follows the opini_article feature flag" do
      allow(FeatureFlag).to receive(:enabled?).and_call_original
      allow(FeatureFlag).to receive(:enabled?).with(:opini_article).and_return(true)
      expect(described_class.enabled?).to be(true)
      allow(FeatureFlag).to receive(:enabled?).with(:opini_article).and_return(false)
      expect(described_class.enabled?).to be(false)
    end
  end

  describe ".related_ids" do
    it "prefers articles from the same channel, excludes the article itself, and caps the size" do
      article = publish(tags: "opini")
      same = Array.new(5) { |i| publish(tags: "opini", score: 10 + i) }
      publish(tags: "ekonomi", score: 99)

      ids = described_class.related_ids(article, limit: 4)
      expect(ids.size).to eq(4)
      expect(ids).not_to include(article.id)
      expect(ids).to all(satisfy { |id| same.map(&:id).include?(id) })
      expect(ids).to eq(same.sort_by { |a| [-a.score, -a.id] }.first(4).map(&:id))
    end

    it "fills with other tags and then popular articles when the channel is thin" do
      article = publish(tags: "opini, ruby")
      channel_mate = publish(tags: "opini")
      tag_mate = publish(tags: "ruby")
      popular = publish(tags: "ekonomi", score: 50)

      expect(described_class.related_ids(article)).to eq([channel_mate.id, tag_mate.id, popular.id])
    end

    it "skips unpublished articles" do
      article = publish(tags: "opini")
      create(:article, tags: "opini", published: false)
      expect(described_class.related_ids(article)).to eq([])
    end

    it "caches by article id and updated_at" do
      article = publish(tags: "opini")
      first = publish(tags: "opini")
      expect(described_class.related_ids(article)).to eq([first.id])

      publish(tags: "opini")
      expect(described_class.related_ids(article)).to eq([first.id])

      article.update_columns(updated_at: 1.minute.from_now)
      expect(described_class.related_ids(article.reload).size).to eq(2)
    end
  end

  describe ".author_ids" do
    it "returns the latest other published articles of the author" do
      article = publish(tags: "opini", user: author)
      older = create(:article, user: author, published: true).tap { |a| a.update_columns(published_at: 3.days.ago) }
      newer = create(:article, user: author, published: true).tap { |a| a.update_columns(published_at: 1.day.ago) }
      create(:article, user: author, published: false)
      publish(tags: "opini")

      expect(described_class.author_ids(article)).to eq([newer.id, older.id])
    end

    it "limits to three" do
      article = publish(tags: "opini", user: author)
      Array.new(5) { create(:article, user: author, published: true) }
      expect(described_class.author_ids(article).size).to eq(3)
    end
  end
end
