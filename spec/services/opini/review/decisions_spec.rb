require "rails_helper"

# Fork Opini Portal (F7a): RequestRevision, Reject, Withdraw, ReturnToDraft.
RSpec.describe "Opini::Review decisions" do # rubocop:disable RSpec/DescribeClass
  let(:author) { create(:user) }
  let(:admin) { create(:user, :admin) }
  let(:article) { opini_submitted_article(author) }

  before do
    opini_create_channels!
    opini_enable_review!
  end

  after { opini_remove_review_flag! }

  shared_examples "a reviewer decision" do |service, state|
    it "moves the review to #{state} and records the event with reasons and notes" do
      result = service.call(admin, article, reason_codes: %w[sumber_kurang], note: opini_valid_note,
                                            internal_note: "Cek ulang data BPS", digest: Opini::Review.digest(article))

      expect(result).to be_success
      article.reload
      expect(article.published).to be(false)
      expect(article.opini_review).to have_attributes(state: state, reviewer_id: admin.id)
      event = article.opini_review_events.order(:id).last
      expect(event).to have_attributes(kind: state, actor_id: admin.id, round: 1, reason_codes: %w[sumber_kurang],
                                       note: opini_valid_note, internal_note: "Cek ulang data BPS")
    end

    it "requires at least one known reason" do
      expect(service.call(admin, article, reason_codes: [], note: opini_valid_note).code).to eq(:invalid_reasons)
      expect(service.call(admin, article, reason_codes: %w[asal], note: opini_valid_note).code)
        .to eq(:invalid_reasons)
    end

    it "requires a note of at least 20 characters" do
      result = service.call(admin, article, reason_codes: %w[lainnya], note: "   terlalu singkat   ")
      expect(result.code).to eq(:note_too_short)
      expect(article.opini_review.reload).to be_menunggu_tinjauan
    end

    it "rejects notes longer than 2000 characters" do
      result = service.call(admin, article, reason_codes: %w[lainnya], note: "a" * 2001)
      expect(result.code).to eq(:note_too_long)
    end

    it "rejects internal notes longer than 2000 characters with a Result" do
      result = service.call(admin, article, reason_codes: %w[lainnya], note: opini_valid_note,
                                            internal_note: "a" * 2001)
      expect(result.code).to eq(:note_too_long)
    end

    it "lets a channel moderator act on their channel but not another" do
      own = service.call(opini_channel_moderator(Opini::Setup::CHANNELS.last[:slug]), article,
                         reason_codes: %w[lainnya], note: opini_valid_note)
      expect(own.code).to eq(:forbidden)

      result = service.call(opini_channel_moderator, article, reason_codes: %w[lainnya], note: opini_valid_note)
      expect(result).to be_success
    end

    it "refuses a stale digest" do
      result = service.call(admin, article, reason_codes: %w[lainnya], note: opini_valid_note, digest: "basi")
      expect(result.code).to eq(:stale)
    end

    it "refuses articles that are not pending" do
      article.opini_review.update!(state: "disetujui")
      result = service.call(admin, article, reason_codes: %w[lainnya], note: opini_valid_note)
      expect(result.code).to eq(:not_pending)
    end
  end

  describe Opini::Review::RequestRevision do
    include_examples "a reviewer decision", described_class, "perlu_revisi"

    it "lets the author resubmit in a new round" do
      described_class.call(admin, article, reason_codes: %w[keterbacaan], note: opini_valid_note)
      article.reload.update!(body_markdown: "Isi yang sudah direvisi.", published: true)
      expect(article.reload.opini_review).to have_attributes(state: "menunggu_tinjauan", round: 2)
    end
  end

  describe Opini::Review::Reject do
    include_examples "a reviewer decision", described_class, "ditolak"

    it "makes the article impossible to publish" do
      described_class.call(admin, article, reason_codes: %w[pelanggaran_pedoman], note: opini_valid_note)
      expect(article.reload.update(published: true)).to be(false)
    end
  end

  describe Opini::Review::Withdraw do
    it "deletes the review and keeps a ditarik event" do
      review_id = article.opini_review.id

      result = described_class.call(author, article)

      expect(result).to be_success
      expect(Opini::ArticleReview.exists?(review_id)).to be(false)
      event = Opini::ArticleReviewEvent.where(article_id: article.id).order(:id).last
      expect(event).to have_attributes(kind: "ditarik", actor_id: author.id, article_review_id: nil, round: 1)
      expect(Opini::Review.status_for(article.reload)).to eq(:draf)
    end

    it "restores perlu_revisi when a previously decided article is withdrawn (no review bypass)" do
      Opini::Review::RequestRevision.call(admin, article, reason_codes: %w[keterbacaan], note: opini_valid_note)
      Article.find(article.id).update!(published: true) # ajuan ulang, putaran 2

      result = described_class.call(author, article)

      expect(result).to be_success
      expect(article.reload.opini_review).to have_attributes(state: "perlu_revisi", round: 2)
      expect(article.opini_review_events.order(:id).last).to have_attributes(kind: "ditarik", actor_id: author.id)
    end

    it "keeps an article returned to draft in the queue after a withdraw" do
      live = Article.create!(user: author, title: "Opini terbit", body_markdown: "Isi opini yang tayang.",
                             tag_list: "#{opini_review_channel}, topik", published: true, opini_review_bypass: true)
      Opini::Review::ReturnToDraft.call(admin, live, reason_codes: %w[sumber_kurang], note: opini_valid_note)
      Article.find(live.id).update!(published: true)
      described_class.call(author, live)

      Article.find(live.id).update!(published: true)

      expect(live.reload.published).to be(false)
      expect(live.opini_review).to be_menunggu_tinjauan
    end

    it "is only for the author" do
      expect(described_class.call(admin, article).code).to eq(:not_author)
    end

    it "is only possible while pending" do
      article.opini_review.update!(state: "perlu_revisi")
      expect(described_class.call(author, article).code).to eq(:not_pending)
    end
  end

  describe Opini::Review::ReturnToDraft do
    let(:published) do
      # Gaya editor v2 (tanpa front matter); dibuat lewat bypass karena flag sudah menyala.
      Article.create!(user: author, title: "Opini terbit", body_markdown: "Isi opini yang sudah tayang.",
                      tag_list: "#{opini_review_channel}, topik", published: true, opini_review_bypass: true)
    end

    it "unpublishes and opens a perlu_revisi review" do
      result = described_class.call(admin, published, reason_codes: %w[sumber_kurang], note: opini_valid_note)

      expect(result).to be_success
      published.reload
      expect(published.published).to be(false)
      expect(published.opini_review).to have_attributes(state: "perlu_revisi", reviewer_id: admin.id)
      expect(published.opini_review_events.pluck(:kind)).to eq(%w[dikembalikan_ke_draf])
    end

    it "sends the article back through the queue when the author republishes" do
      described_class.call(admin, published, reason_codes: %w[sumber_kurang], note: opini_valid_note)
      republished = Article.find(published.id) # objek baru, tanpa opini_review_bypass dari setup
      republished.update!(published: true)
      expect(republished.reload.published).to be(false)
      expect(republished.opini_review).to be_menunggu_tinjauan
    end

    it "can revoke the author's trusted writer role" do
      author.add_role(Opini::Review::TRUST_ROLE)
      described_class.call(admin, published, reason_codes: %w[pelanggaran_pedoman], note: opini_valid_note,
                                             revoke_trust: true)
      expect(Opini::Review.role_names(author)).not_to include("opini_trusted_writer")
      expect(published.opini_review_events.pluck(:kind)).to include("trust_dicabut")
    end

    it "lets only staff revoke trust" do
      result = described_class.call(opini_channel_moderator, published, reason_codes: %w[lainnya],
                                                                        note: opini_valid_note, revoke_trust: true)
      expect(result.code).to eq(:forbidden)
      expect(published.reload.published).to be(true)
    end

    it "refuses drafts" do
      result = described_class.call(admin, article, reason_codes: %w[lainnya], note: opini_valid_note)
      expect(result.code).to eq(:not_published)
    end
  end
end
