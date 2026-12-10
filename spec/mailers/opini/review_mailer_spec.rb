require "rails_helper"

# Fork Opini Portal (F7b): email status tinjauan ke penulis. Tanpa catatan internal / nama peninjau.
RSpec.describe Opini::ReviewMailer do
  let(:author) { create(:user, name: "Penulis Baru") }
  let(:reviewer) { create(:user, :admin, name: "Peninjau Rahasia") }
  let(:article) { opini_submitted_article(author) }
  let(:internal) { "CATATAN-INTERNAL-JANGAN-BOCOR" }

  before do
    # Fork Opini Portal (UX5): surel memakai bahasa situs; produksi memakai "id".
    allow(Settings::UserExperience).to receive(:default_locale).and_return("id")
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

  around { |example| I18n.with_locale(:id, &example) }

  describe "#ringkasan_harian" do
    include ActiveSupport::Testing::TimeHelpers

    let(:moderator) { opini_channel_moderator }

    it "memuat jumlah ajuan, SLA, laporan dan tautan ke 10 ajuan tertua dalam kanal" do
      freeze_time do
        posts = Array.new(11) do |index|
          opini_submitted_article(author).tap do |post|
            post.opini_review.update!(submitted_at: (50 - index).hours.ago)
          end
        end
        opini_submitted_article(author, tag_list: Opini::Setup::CHANNELS.second[:slug])
        reported = create(:article, user: reviewer, tags: opini_review_channel)
        create(:vomit_reaction, reactable: reported)

        mail = described_class.with(user: moderator).ringkasan_harian
        body = body_of(mail)

        expect(mail.to).to eq([moderator.email])
        expect(mail.html_part).to be_present
        expect(mail.text_part).to be_present
        expect(body).to include("Menunggu: 11", "Melewati 48 jam: 2", "Dilaporkan: 1", "2 hari")
        expect(body).to include(*posts.first(10).map { |post| "/mod/tinjauan/#{post.id}" })
        expect(body).not_to include(%r{/mod/tinjauan/#{posts.last.id}\b})
        expect(body.index(posts[0].title)).to be < body.index(posts[1].title)
      end
    end

    it "membatalkan surel jika izin peninjau dicabut setelah penjadwalan" do
      opini_submitted_article(author)
      moderator.remove_role(:tag_moderator, Tag.find_by(name: opini_review_channel))

      expect(described_class.with(user: moderator).ringkasan_harian.message.to).to be_nil
    end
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

  # Fork Opini Portal (UX5): job Sidekiq berjalan dengan I18n.locale :en, subjek dan isi tetap bahasa situs.
  describe "locale surel (UX5)" do
    let(:event) { last_event(Opini::Review::RequestRevision) }

    def deliver_in(locale)
      I18n.with_locale(locale) do
        mail = described_class.with(event: event, user: author).perlu_revisi
        [mail.subject, body_of(mail)]
      end
    end

    it "tetap berbahasa Indonesia bila I18n.locale :en dan bahasa situs id" do
      allow(Settings::UserExperience).to receive(:default_locale).and_return("id")
      subject_line, body = deliver_in(:en)

      community = Settings::Community.community_name
      expect(subject_line).to eq(I18n.t("opini.review.mailer.perlu_revisi.subject", title: article.title,
                                                                                    community: community, locale: :id))
      expect(subject_line).not_to include("Needs revision")
      expect(body).to include(Opini::Review::Reasons.label("sumber_kurang"))
    end

    it "memakai :id bila bahasa situs tidak dikenal" do
      allow(Settings::UserExperience).to receive(:default_locale).and_return("xx")
      subject_line, = deliver_in(:en)

      expect(subject_line).not_to include("Needs revision")
    end

    it "mengembalikan I18n.locale pemanggil setelah surel dibuat" do
      allow(Settings::UserExperience).to receive(:default_locale).and_return("id")
      I18n.with_locale(:en) do
        described_class.with(event: event, user: author).perlu_revisi.subject
        expect(I18n.locale).to eq(:en)
      end
    end
  end

  describe "#dikembalikan_ke_draf" do
    it "menjelaskan bahwa tulisan yang sudah tayang telah dikembalikan ke draf" do
      published = create(:article, user: author, published: false)
      published.update_columns(published: true, published_at: 2.days.ago)
      Opini::Review::ReturnToDraft.call(reviewer, published, reason_codes: ["sumber_kurang"],
                                                             note: opini_valid_note, internal_note: internal)
      event = published.opini_review_events.find_by!(kind: "dikembalikan_ke_draf")
      mail = described_class.with(event: event, user: author).dikembalikan_ke_draf

      expect(mail.subject).to include("dikembalikan ke draf")
      expect(body_of(mail)).to include(opini_valid_note, "#{published.path}/edit")
      expect(body_of(mail)).not_to include(internal)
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
