require "rails_helper"

# Fork Opini Portal (F7a): gerbang before_validation pada Article (rencana F7 bag. 2.2 dan 8).
RSpec.describe Opini::ArticleReviewGate do
  let(:channel) { Opini::Setup::CHANNELS.first[:slug] }
  let(:author) { create(:user) }

  before do
    Opini::Setup::CHANNELS.each { |c| create(:tag, name: c[:slug], supported: true) }
  end

  after do
    [Opini::Review::FLAG, Opini::Editor::FLAG].each { |flag| FeatureFlag.remove(flag) if FeatureFlag.exist?(flag) }
  end

  def enable!
    FeatureFlag.enable(Opini::Review::FLAG)
  end

  # Artikel bergaya editor v2 (tanpa front matter).
  def new_article(**attrs)
    Article.new({ user: author, title: "Judul opini #{SecureRandom.hex(3)}", body_markdown: "Isi tulisan opini.",
                  tag_list: "#{channel}, topik", published: true }.merge(attrs))
  end

  describe "with the flag off" do
    it "publishes exactly like upstream and creates no review" do
      article = new_article
      article.save!
      expect(article.reload.published).to be(true)
      expect(article.published_at).to be_present
      expect(Opini::ArticleReview.count).to eq(0)
    end
  end

  describe "with the flag on" do
    before { enable! }

    it "stages a new writer's publish as a draft waiting for review" do
      article = new_article
      expect(article.save).to be(true)

      article.reload
      expect(article.published).to be(false)
      expect(article.published_at).to be_nil
      review = article.opini_review
      expect(review).to have_attributes(state: "menunggu_tinjauan", round: 1, author_id: author.id,
                                        channel: channel, requested_published_at: nil)
      expect(review.submitted_at).to be_within(1.minute).of(Time.current)
      expect(review.content_digest).to eq(Opini::Review.digest(article))
      expect(article.opini_review_events.pluck(:kind, :actor_id, :round)).to eq([["diajukan", author.id, 1]])
    end

    it "captures `published: true` in front matter (editor v1/API)" do
      article = create(:article, user: author, published: true, tags: "#{channel}, topik")
      expect(article.reload.published).to be(false)
      expect(article.opini_review).to be_menunggu_tinjauan
    end

    it "captures direct model writes (Feeds/Automations path)" do
      article = Article.create!(user: author, title: "Langsung", body_markdown: "Isi", published: true)
      expect(article.reload.published).to be(false)
      expect(article.opini_review.channel).to be_nil
    end

    it "keeps the author's schedule as requested_published_at" do
      at = 3.days.from_now.change(usec: 0)
      article = new_article(published_at: at)
      article.save!
      expect(article.reload.published_at).to be_nil
      expect(article.opini_review.requested_published_at).to eq(at)
    end

    it "stages a draft that is published later through an update" do
      article = new_article(published: false)
      article.save!
      expect(article.opini_review).to be_nil

      expect(article.update(published: true)).to be(true)
      expect(article.reload.published).to be(false)
      expect(article.opini_review).to be_menunggu_tinjauan
    end

    it "only refreshes the digest when publish is pressed again while pending" do
      article = new_article
      article.save!
      first_submitted_at = article.opini_review.submitted_at

      article.update!(body_markdown: "Isi yang sudah diperbaiki.", published: true)

      review = article.reload.opini_review
      expect(review.round).to eq(1)
      expect(review.submitted_at).to eq(first_submitted_at)
      expect(review.content_digest).to eq(Opini::Review.digest(article))
      expect(article.opini_review_events.count).to eq(1)
    end

    it "starts a new round when resubmitted after a revision request" do
      article = new_article
      article.save!
      article.opini_review.update!(state: "perlu_revisi")

      article.update!(published: true)

      review = article.reload.opini_review
      expect(review).to have_attributes(state: "menunggu_tinjauan", round: 2)
      expect(article.opini_review_events.order(:id).pluck(:kind)).to eq(%w[diajukan diajukan_ulang])
    end

    it "refuses to publish a rejected article (record invalid, nothing saved)" do
      article = new_article
      article.save!
      article.opini_review.update!(state: "ditolak")

      expect(article.update(published: true)).to be(false)
      expect(article.errors[:base]).to include(I18n.t("opini.review.errors.rejected"))
      expect(article.reload.published).to be(false)
      expect(article.opini_review_events.count).to eq(1)
    end

    it "lets exempt authors publish directly" do
      author.add_role(:admin)
      article = new_article
      article.save!
      expect(article.reload.published).to be(true)
      expect(article.opini_review).to be_nil
    end

    it "lets the bypass (used by Approve) publish" do
      article = new_article(published: false)
      article.save!
      article.opini_review_bypass = true
      article.update!(published: true)
      expect(article.reload.published).to be(true)
    end

    it "does not touch edits of an already published article" do
      article = new_article
      article.opini_review_bypass = true
      article.save!
      reloaded = Article.find(article.id)
      reloaded.update!(title: "Judul baru yang lain")
      expect(reloaded.reload.published).to be(true)
      expect(Opini::ArticleReview.count).to eq(0)
    end

    it "does not create a review when the article is invalid" do
      article = new_article(title: "")
      expect(article.save).to be(false)
      expect(Opini::ArticleReview.count).to eq(0)
    end

    it "still requires an official channel on submission when the Opini editor is on" do
      FeatureFlag.enable(Opini::Editor::FLAG)
      article = new_article(tag_list: "topik")
      expect(article.save).to be(false)
      expect(article.errors[:base]).to include(I18n.t("views.opini.editor.errors.channel_required"))
    end
  end
end
