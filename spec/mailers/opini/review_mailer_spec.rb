require "rails_helper"

# Fork Opini Portal (F7b): email status tinjauan ke penulis. Tanpa catatan internal / nama peninjau.
RSpec.describe Opini::ReviewMailer do
  let(:author) { create(:user, name: "Penulis Baru") }
  let(:reviewer) { create(:user, :admin, name: "Peninjau Rahasia") }
  let(:article) { opini_submitted_article(author) }
  let(:internal) { "CATATAN-INTERNAL-JANGAN-BOCOR" }

  before do
    opini_create_channels!
    opini_enable_review!
  end

  after { opini_remove_review_flag! }

  def last_event(service, **extra)
    service.call(reviewer, article, reason_codes: %w[sumber_kurang judul_menyesatkan], note: opini_valid_note,
                                    internal_note: internal, **extra)
    article.opini_review_events.order(:id).last
  end

  def body_of(mail)
    parts = mail.body.parts.presence || [mail]
    parts.map { |part| part.body.decoded }.join("\n")
  end

  describe "#perlu_revisi" do
    let(:event) { last_event(Opini::Review::RequestRevision) }
    let(:mail) { described_class.with(event: event, user: author).perlu_revisi }

    it "is addressed to the author with an Indonesian subject mentioning the title" do
      expect(mail.to).to eq([author.email])
      expect(mail.subject).to include(article.title)
    end

    it "contains the note, the reasons and the editor link" do
      body = body_of(mail)

      expect(body).to include(opini_valid_note)
      expect(body).to include(Opini::Review::Reasons.label("sumber_kurang"))
      expect(body).to include(Opini::Review::Reasons.label("judul_menyesatkan"))
      expect(body).to include("#{article.path}/edit")
    end

    it "has both HTML and text parts and never leaks internal data" do
      expect(mail.html_part).to be_present
      expect(mail.text_part).to be_present
      expect(body_of(mail)).not_to include(internal, reviewer.name, reviewer.username)
    end

    it "is enqueued with deliver_later" do
      expect { mail.deliver_later }.to have_enqueued_mail(described_class, :perlu_revisi)
    end
  end

  describe "#ditolak" do
    it "contains the note and the guidelines link, not the internal note" do
      event = last_event(Opini::Review::Reject)
      body = body_of(described_class.with(event: event, user: author).ditolak)

      expect(body).to include(opini_valid_note)
      expect(body).to include("/code-of-conduct")
      expect(body).not_to include(internal)
    end
  end

  describe "#disetujui" do
    it "mengarahkan penulis ke editor ketika tulisan masih terjadwal" do
      article.opini_review.update!(requested_published_at: 2.days.from_now)
      Opini::Review::Approve.call(reviewer, article)
      event = article.opini_review_events.order(:id).last
      mail = described_class.with(event: event, user: author).disetujui

      expect(body_of(mail)).to include("#{article.reload.path}/edit")
    end

    it "links to the published article" do
      Opini::Review::Approve.call(reviewer, article)
      event = article.opini_review_events.order(:id).last
      mail = described_class.with(event: event, user: author).disetujui

      expect(body_of(mail)).to include(article.reload.path)
      expect(mail.subject).to include(article.title)
    end
  end

  describe "#trust_diberikan" do
    it "congratulates the author without an article-specific note" do
      event = Opini::ArticleReviewEvent.create!(article_id: article.id, actor: nil, kind: "trust_diberikan")
      mail = described_class.with(event: event, user: author).trust_diberikan

      expect(mail.to).to eq([author.email])
      expect(body_of(mail)).to include(I18n.t("opini.review.mailer.trust_diberikan.intro"))
    end
  end
end
