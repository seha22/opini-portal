require "rails_helper"

# Fork Opini Portal (F8): aturan kurasi terlihat (Pilihan, Artikel Utama, Diangkat Kembali).
RSpec.describe Opini::Curation do
  include ActiveSupport::Testing::TimeHelpers

  # Validasi Forem melarang published_at lampau saat create; set langsung setelahnya.
  def old_article(days)
    create(:article).tap { |item| item.update_columns(published_at: days.days.ago) }
  end

  let(:staff) { create(:user, :super_admin) }
  let(:article) { create(:article, featured: true) }

  before { FeatureFlag.enable(described_class::FLAG) }

  after { FeatureFlag.remove(described_class::FLAG) if FeatureFlag.exist?(described_class::FLAG) }

  def headline_ids
    Opini::ArticleCuration.active_headlines.pluck(:article_id)
  end

  describe "authorization" do
    it "lets admin, super admin and super moderator act" do
      [create(:user, :admin), create(:user, :super_admin), create(:user, :super_moderator)].each do |user|
        expect(described_class.staff?(user)).to be(true)
      end
    end

    it "rejects channel moderators, trusted users, authors and anonymous" do
      tag = create(:tag, name: "opini", supported: true)
      moderator = create(:user).tap { |user| user.add_role(:tag_moderator, tag) }
      [moderator, create(:user, :trusted), article.user, nil].each do |user|
        expect(described_class.staff?(user)).to be(false)
        expect(described_class.headline!(user, article)).not_to be_success
      end
      expect(Opini::ArticleCuration.count).to eq(0)
    end

    it "does nothing when the flag is off" do
      FeatureFlag.disable(described_class::FLAG)
      result = described_class.headline!(staff, article)
      expect(result.code).to eq(:disabled)
      expect(Opini::ArticleCuration.count).to eq(0)
    end

    it "refuses unpublished articles" do
      draft = create(:article, published: false)
      expect(described_class.feature!(staff, draft).code).to eq(:not_published)
    end
  end

  describe "Pilihan" do
    it "features and unfeatures through Article#featured" do
      plain = create(:article)
      expect(described_class.feature!(staff, plain)).to be_success
      expect(plain.reload.featured).to be(true)
      expect(described_class.feature!(staff, plain).code).to eq(:already_featured)
      expect(described_class.unfeature!(staff, plain)).to be_success
      expect(plain.reload.featured).to be(false)
      expect(described_class.unfeature!(staff, plain).code).to eq(:not_featured)
    end
  end

  describe "Artikel Utama" do
    it "marks a headline and keeps the article featured" do
      plain = create(:article)
      expect(described_class.headline!(staff, plain)).to be_success
      expect(plain.reload.featured).to be(true)
      curation = Opini::ArticleCuration.find_by(article_id: plain.id)
      expect(curation.headline_at).to be_present
      expect(curation.headline_by).to eq(staff)
    end

    it "does not mark twice and can be revoked while the article stays featured" do
      described_class.headline!(staff, article)
      expect(described_class.headline!(staff, article).code).to eq(:already_headline)
      expect(described_class.unheadline!(staff, article)).to be_success
      expect(article.reload.featured).to be(true)
      expect(headline_ids).to be_empty
      expect(described_class.unheadline!(staff, article).code).to eq(:not_headline)
    end

    it "demotes the oldest headline when the slots are full" do
      articles = Array.new(described_class::HEADLINE_SLOTS + 1) { create(:article) }
      articles.each_with_index do |item, index|
        travel_to((index + 1).minutes.from_now) { described_class.headline!(staff, item) }
      end
      expect(headline_ids.size).to eq(described_class::HEADLINE_SLOTS)
      expect(headline_ids).not_to include(articles.first.id)
      expect(headline_ids.first).to eq(articles.last.id)
      expect(articles.first.reload.featured).to be(true)
    end

    it "revoking Pilihan revokes Utama" do
      described_class.headline!(staff, article)
      described_class.unfeature!(staff, article)
      expect(headline_ids).to be_empty
      expect(Opini::ArticleCuration.find_by(article_id: article.id).headline_at).to be_nil
    end

    it "clears a stale headline so it does not come back when re-featured elsewhere later" do
      described_class.headline!(staff, article)
      article.update_columns(featured: false)
      described_class.clear_stale_headlines!
      article.update_columns(featured: true)
      expect(headline_ids).to be_empty
      expect(described_class.labels_for([article])[article.id]).to eq([:featured])
    end

    it "refuses an article without published_at" do
      article.update_columns(published_at: nil)
      expect(described_class.headline!(staff, article).code).to eq(:not_published)
    end

    it "purges the home page at the edge and bumps the cache version after a change" do
      allow(EdgeCache::PurgeByKey).to receive(:call)
      before_token = described_class.cache_token
      described_class.feature!(staff, create(:article))
      expect(EdgeCache::PurgeByKey).to have_received(:call).with(%w[main_app_home_page opini-home],
                                                                 fallback_paths: ["/"])
      expect(described_class.cache_token).not_to eq(before_token)
    end

    it "hides a headline whose Pilihan was removed elsewhere, without touching it" do
      described_class.headline!(staff, article)
      article.update_columns(featured: false)
      expect(headline_ids).to be_empty
    end
  end

  describe "Diangkat Kembali" do
    it "needs an article published at least 30 days ago" do
      recent = old_article(10)
      result = described_class.resurface!(staff, recent)
      expect(result.code).to eq(:too_recent)
      expect(result.message).to include("30")
    end

    it "resurfaces and revokes without changing published_at" do
      old = old_article(45)
      published_at = old.published_at
      expect(described_class.resurface!(staff, old)).to be_success
      expect(old.reload.published_at).to be_within(1.second).of(published_at)
      expect(described_class.resurface!(staff, old).code).to eq(:already_resurfaced)
      expect(Opini::ArticleCuration.active_resurfaced.pluck(:article_id)).to eq([old.id])
      expect(described_class.unresurface!(staff, old)).to be_success
      expect(described_class.unresurface!(staff, old).code).to eq(:not_resurfaced)
    end

    it "does not touch the featured status or Pilihan order" do
      old = old_article(45)
      described_class.resurface!(staff, old)
      expect(old.reload.featured).to be(false)
    end

    it "lists the most recently resurfaced first and limits the display" do
      items = Array.new(described_class::RESURFACE_DISPLAY + 1) { old_article(60) }
      items.each_with_index do |item, i|
        travel_to((i + 1).minutes.from_now) { described_class.resurface!(staff, item) }
      end
      ids = described_class.resurfaced_ids
      expect(ids.size).to eq(described_class::RESURFACE_DISPLAY)
      expect(ids.first).to eq(items.last.id)
    end
  end

  describe ".labels_for" do
    it "returns labels with one query for the whole list and nothing when the flag is off" do
      headline = create(:article, featured: true)
      picked = create(:article, featured: true)
      old = old_article(40)
      described_class.headline!(staff, headline)
      described_class.resurface!(staff, old)

      labels = nil
      queries = count_queries { labels = described_class.labels_for([headline, picked, old]) }
      expect(labels).to eq(headline.id => [:headline], picked.id => [:featured], old.id => [:resurfaced])
      expect(queries).to eq(1)

      FeatureFlag.disable(described_class::FLAG)
      expect(described_class.labels_for([headline])).to eq({})
    end

    def count_queries(&block)
      count = 0
      counter = lambda do |*, payload|
        count += 1 unless payload[:name] == "SCHEMA" || payload[:sql].match?(/pg_|flipper/i)
      end
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
      count
    end
  end

  describe ".cache_token" do
    it "is empty when the flag is off and changes after a curation change" do
      before_token = described_class.cache_token
      expect(before_token).to start_with("c")
      described_class.bump_version!
      FeatureFlag.disable(described_class::FLAG)
      expect(described_class.cache_token).to eq("")
    end
  end
end
