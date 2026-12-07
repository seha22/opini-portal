require "rails_helper"

# Fork Opini Portal (F7b): bagian `review` pada payload editor (data-opini-editor).
RSpec.describe Opini::Review::AuthorPayload do
  let(:author) { create(:user) }
  let(:reviewer) { create(:user, :admin, name: "Peninjau Rahasia") }
  let(:internal) { "CATATAN-INTERNAL-JANGAN-BOCOR" }

  before do
    opini_create_channels!
    opini_enable_review!
  end

  after { opini_remove_review_flag! }

  it "is nil when the review flag is off" do
    opini_remove_review_flag!

    expect(described_class.call(Article.new(user: author))).to be_nil
  end

  it "marks a new writer's fresh article as gated (required)" do
    payload = described_class.call(Article.new(user: author))

    expect(payload).to include(required: true, status: "draf", latest: nil, history: [], withdraw_url: nil)
    expect(payload[:labels]).to include(:submit_label, :resubmit_label)
  end

  it "is not required for staff or graduated writers" do
    expect(described_class.call(Article.new(user: reviewer))[:required]).to be(false)

    author.add_role(Opini::Review::TRUST_ROLE)
    expect(described_class.call(Article.new(user: author))[:required]).to be(false)
  end

  it "reports waiting status with a withdraw url" do
    article = opini_submitted_article(author)
    payload = described_class.call(article)

    expect(payload).to include(status: "menunggu_tinjauan", round: 1, withdraw_url: "/mod/tinjauan/#{article.id}/tarik")
    expect(payload[:history].pluck(:kind)).to eq(%w[diajukan])
  end

  context "when the reviewer asked for a revision" do
    let(:article) { opini_submitted_article(author) }

    before do
      Opini::Review::RequestRevision.call(reviewer, article, reason_codes: %w[sumber_kurang judul_menyesatkan],
                                                             note: opini_valid_note, internal_note: internal)
    end

    it "exposes the latest note with reason texts and no withdraw url" do
      payload = described_class.call(article.reload)

      expect(payload).to include(status: "perlu_revisi", withdraw_url: nil)
      expect(payload[:latest]).to include(kind: "perlu_revisi", note: opini_valid_note)
      expect(payload[:latest][:reasons].pluck(:code)).to eq(%w[sumber_kurang judul_menyesatkan])
      expect(payload[:latest][:reasons].first[:label]).to eq(Opini::Review::Reasons.label("sumber_kurang"))
    end

    it "never exposes the internal note or the reviewer's identity" do
      json = described_class.call(article.reload).to_json

      expect(json).not_to include(internal)
      expect(json).not_to include(reviewer.name, reviewer.username, "internal_note", "actor", "reviewer")
    end

    it "lists the history oldest first, labelling reviewer actions as the curation team" do
      history = described_class.call(article.reload)[:history]

      expect(history.pluck(:kind)).to eq(%w[diajukan perlu_revisi])
      expect(history.pluck(:by)).to eq(%w[author team])
    end
  end

  it "reports a rejected article with the guidelines link" do
    article = opini_submitted_article(author)
    Opini::Review::Reject.call(reviewer, article, reason_codes: %w[pelanggaran_pedoman], note: opini_valid_note)
    payload = described_class.call(article.reload)

    expect(payload).to include(status: "ditolak", guidelines_url: "/code-of-conduct")
    expect(payload[:latest][:kind]).to eq("ditolak")
  end

  it "leaves out trust events from the history" do
    article = opini_submitted_article(author)
    Opini::ArticleReviewEvent.create!(article_id: article.id, actor: nil, kind: "trust_diberikan")

    expect(described_class.call(article)[:history].pluck(:kind)).to eq(%w[diajukan])
  end
end
