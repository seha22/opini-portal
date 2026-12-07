require "rails_helper"

# Fork Opini Portal (F7b): notifikasi in-app + email untuk penulis (docs/opini-f7-plan.md bag. 4.4).
RSpec.describe Opini::Review::Notifier do
  include ActiveJob::TestHelper

  let(:author) { create(:user) }
  let(:reviewer) { create(:user, :admin) }
  let(:article) { opini_submitted_article(author) }
  let(:internal) { "RAHASIA internal peninjau" }

  before do
    opini_create_channels!
    opini_enable_review!
  end

  after { opini_remove_review_flag! }

  def decide!(service = Opini::Review::RequestRevision, **extra)
    service.call(reviewer, article, reason_codes: %w[sumber_kurang], note: opini_valid_note,
                                    internal_note: internal, **extra)
    article.opini_review_events.order(:id).last
  end

  def notifications
    Notification.where(user_id: author.id, notifiable: article, action: "OpiniReview")
  end

  describe ".deliver" do
    it "mengabaikan konfirmasi ajuan yang diproses setelah keputusan" do
      submission = article.opini_review_events.order(:id).last
      described_class.deliver(decide!)

      expect { described_class.deliver(submission) }.not_to change { notifications.sole.id }
      expect(notifications.sole.json_data["status"]).to eq("perlu_revisi")
    end

    it "tidak mengirim ulang surel saat event yang sama diproses kembali" do
      event = decide!
      described_class.deliver(event)

      expect { described_class.deliver(event) }.not_to have_enqueued_mail
    end

    it "melewati event yang masih mengantre setelah fitur dimatikan" do
      event = decide!
      opini_remove_review_flag!

      expect { described_class.deliver(event) }.not_to change(notifications, :count)
    end

    it "creates an in-app notification with status, reasons and an excerpt, without internal data" do
      event = decide!
      described_class.deliver(event)

      notification = notifications.sole
      data = notification.json_data
      expect(data).to include("status" => "perlu_revisi", "reason_codes" => %w[sumber_kurang])
      expect(data["note_excerpt"]).to eq(opini_valid_note)
      expect(data["article"]).to include("title" => article.title, "path" => article.path,
                                         "edit_path" => "#{article.path}/edit")
      expect(notification.subforem_id).to eq(article.subforem_id)
      expect(notification.json_data.to_json).not_to include(internal, reviewer.username, reviewer.name)
    end

    it "replaces the earlier OpiniReview notification for the same author and article" do
      described_class.deliver(article.opini_review_events.order(:id).last) # diajukan
      expect(notifications.sole.json_data["status"]).to eq("menunggu_tinjauan")

      described_class.deliver(decide!)

      expect(notifications.sole.json_data["status"]).to eq("perlu_revisi")
    end

    it "truncates a long note in the excerpt" do
      Opini::Review::RequestRevision.call(reviewer, article, reason_codes: %w[lainnya], note: "k" * 600)
      described_class.deliver(article.opini_review_events.order(:id).last)

      expect(notifications.sole.json_data["note_excerpt"].length).to be <= 200
    end

    it "sends email only for decisions, not for the submission confirmation" do
      expect do
        described_class.deliver(article.opini_review_events.order(:id).last) # diajukan
      end.not_to have_enqueued_mail

      expect { described_class.deliver(decide!) }
        .to have_enqueued_mail(Opini::ReviewMailer, :perlu_revisi)
    end

    it "maps rejection and approval to their own mail" do
      expect { described_class.deliver(decide!(Opini::Review::Reject)) }
        .to have_enqueued_mail(Opini::ReviewMailer, :ditolak)

      other = opini_submitted_article(create(:user))
      Opini::Review::Approve.call(reviewer, other)
      expect { described_class.deliver(other.opini_review_events.order(:id).last) }
        .to have_enqueued_mail(Opini::ReviewMailer, :disetujui)
    end

    it "skips the email when the author has no confirmed email" do
      author.update_columns(confirmed_at: nil)

      expect { described_class.deliver(decide!) }.not_to have_enqueued_mail
      expect(notifications.count).to eq(1)
    end

    it "skips the email when the author's email is blank" do
      author.update_columns(email: nil)

      expect { described_class.deliver(decide!) }.not_to have_enqueued_mail
    end

    it "gives graduation its own notification without deleting the approval one" do
      described_class.deliver(decide!(Opini::Review::Reject)) # ada notifikasi OpiniReview
      event = Opini::ArticleReviewEvent.create!(article_id: article.id, actor: nil, kind: "trust_diberikan")

      expect { described_class.deliver(event) }.to have_enqueued_mail(Opini::ReviewMailer, :trust_diberikan)

      expect(notifications.count).to eq(1)
      expect(Notification.where(user_id: author.id, action: "OpiniReviewTrust").count).to eq(1)
    end

    it "ignores kinds that need no notification" do
      event = Opini::ArticleReviewEvent.create!(article_id: article.id, actor: author, kind: "ditarik")

      expect { described_class.deliver(event) }.not_to change(Notification, :count)
    end
  end

  describe ".enqueue" do
    it "schedules the worker for a notifiable event" do
      event = decide!

      expect { described_class.enqueue(event) }.to change(Opini::ReviewNotifyWorker.jobs, :size).by(1)
    end

    it "never raises into the caller" do
      allow(Opini::ReviewNotifyWorker).to receive(:perform_async).and_raise(Redis::CannotConnectError)

      expect { described_class.enqueue(decide!) }.not_to raise_error
    end
  end

  describe "hooks in the review actions" do
    it "enqueues a notification when a post is submitted" do
      expect { article }.to change(Opini::ReviewNotifyWorker.jobs, :size).by(1)
    end

    it "enqueues one when the reviewer approves, rejects or asks for revision" do
      article
      expect { Opini::Review::Approve.call(reviewer, article) }
        .to change(Opini::ReviewNotifyWorker.jobs, :size).by_at_least(1)

      other = opini_submitted_article(create(:user))
      expect { Opini::Review::Reject.call(reviewer, other, reason_codes: %w[lainnya], note: opini_valid_note) }
        .to change(Opini::ReviewNotifyWorker.jobs, :size).by(1)
    end

    it "keeps the decision when notifying fails" do
      article
      allow(Opini::ReviewNotifyWorker).to receive(:perform_async).and_raise(Redis::CannotConnectError)

      result = Opini::Review::Approve.call(reviewer, article)

      expect(result).to be_success
      expect(article.reload.published).to be(true)
    end

    it "notifies automatic graduation but not the grandfather rake path" do
      writer = create(:user, created_at: 3.days.ago)
      opini_remove_review_flag! # artikel terbit langsung (tanpa gerbang)
      create(:article, user: writer)
      opini_enable_review!
      Opini::ReviewNotifyWorker.jobs.clear

      Opini::Review::Trust.grandfather!(min_published: 1)
      expect(Opini::Review::Trust.trusted?(writer)).to be(true)
      expect(Opini::ReviewNotifyWorker.jobs.size).to eq(0)

      Opini::Review::Trust.revoke!(writer, actor: nil)
      allow(Opini::Review::Trust).to receive(:eligible?).and_return(true)
      Opini::Review::Trust.maybe_graduate!(writer)
      expect(Opini::ReviewNotifyWorker.jobs.size).to eq(1)
    end
  end
end
