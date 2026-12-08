require "rails_helper"

# Fork Opini Portal (F7d): notifikasi lonceng ke peninjau untuk pengajuan baru.
RSpec.describe Opini::Review::ReviewerNotifier do
  include ActiveJob::TestHelper

  let(:author) { create(:user) }
  let(:co_author) { create(:user, :admin) }
  let(:article) { opini_submitted_article(author, co_author_ids: [co_author.id]) }
  let(:action) { described_class::ACTION }
  let(:admin) { create(:user, :admin) }
  let(:super_admin) { create(:user, :super_admin) }
  let(:super_moderator) { create(:user, :super_moderator) }
  let(:channel_mod) { opini_channel_moderator }
  let(:other_channel_mod) { opini_channel_moderator(Opini::Setup::CHANNELS.second[:slug]) }
  let(:trusted) { create(:user, :trusted) }
  let(:regular) { create(:user) }

  # Kanal harus ada sebelum moderator kanal dibuat; semua akun dipaksa ada sebelum pengajuan.
  before do
    opini_create_channels!
    opini_enable_review!
    [admin, super_admin, super_moderator, channel_mod, other_channel_mod, trusted, regular]
  end

  after { opini_remove_review_flag! }

  def submission_event
    article.opini_review_events.where(kind: %w[diajukan diajukan_ulang]).order(:id).last
  end

  def rows
    Notification.where(notifiable: article, action: action)
  end

  def recipients
    rows.pluck(:user_id)
  end

  # Abaikan notifikasi milik pengguna bawaan basis data (mis. admin seed) yang bukan bagian skenario.
  def scenario_recipients(*users)
    recipients & users.flatten.map(&:id)
  end

  describe ".deliver" do
    it "notifies staff and the article channel moderator only" do
      described_class.deliver(submission_event)

      expect(scenario_recipients(admin, super_admin, super_moderator, channel_mod))
        .to contain_exactly(admin.id, super_admin.id, super_moderator.id, channel_mod.id)
      expect(scenario_recipients(author, co_author, other_channel_mod, trusted, regular)).to be_empty
    end

    it "excludes the author, co-author, other-channel moderators, trusted and regular users" do
      described_class.deliver(submission_event)

      excluded = [author, co_author, other_channel_mod, trusted, regular].map(&:id)
      expect(recipients & excluded).to be_empty
    end

    it "does not notify blocked staff" do
      admin.add_role(:suspended)
      described_class.deliver(submission_event)

      expect(recipients).not_to include(admin.id)
    end

    it "stores event id, round, submitter and article data" do
      event = submission_event
      described_class.deliver(event)

      data = rows.find_by(user_id: admin.id).json_data
      expect(data).to include("event_id" => event.id, "kind" => "diajukan", "round" => event.round,
                              "submitter" => include("name" => author.name))
      expect(data["article"]).to include("id" => article.id, "title" => article.title)
      expect(data["review_path"]).to eq(Rails.application.routes.url_helpers.opini_review_path(article.id))
    end

    it "is idempotent when the same event is processed twice" do
      event = submission_event
      described_class.deliver(event)

      expect { described_class.deliver(event) }.not_to change(rows, :count)
    end

    it "reuses the row on resubmission: unread, new event id, newer notified_at" do
      first = submission_event
      described_class.deliver(first)
      row = rows.find_by(user_id: admin.id)
      row.update_columns(read: true, notified_at: 2.days.ago)

      Opini::Review::RequestRevision.call(admin, article, reason_codes: %w[sumber_kurang], note: opini_valid_note)
      article.reload.update!(published: true)
      second = submission_event
      expect(second.kind).to eq("diajukan_ulang")

      expect { described_class.deliver(second) }.not_to change(rows, :count)
      row.reload
      expect(row.read).to be(false)
      expect(row.json_data).to include("event_id" => second.id, "kind" => "diajukan_ulang")
      expect(row.notified_at).to be > 1.hour.ago
    end

    it "does not overwrite a newer event with a late older one" do
      first = submission_event
      Opini::Review::RequestRevision.call(admin, article, reason_codes: %w[sumber_kurang], note: opini_valid_note)
      article.reload.update!(published: true)
      second = submission_event
      described_class.deliver(second)

      expect { described_class.deliver(first) }.not_to(change { rows.find_by(user_id: admin.id).json_data["event_id"] })
    end

    it "does nothing when the flag is off" do
      event = submission_event
      opini_remove_review_flag!

      expect { described_class.deliver(event) }.not_to change(Notification, :count)
    end

    it "ignores non-submission events" do
      Opini::Review::RequestRevision.call(admin, article, reason_codes: %w[sumber_kurang], note: opini_valid_note)
      event = article.opini_review_events.order(:id).last

      expect { described_class.deliver(event) }.not_to change(rows, :count)
    end

    it "skips when the article is no longer awaiting review" do
      event = submission_event
      Opini::Review::Approve.call(admin, article)

      expect { described_class.deliver(event) }.not_to change(rows, :count)
    end

    it "sends no email and leaves the author notification alone" do
      described_class.deliver(submission_event)
      Opini::Review::Notifier.deliver(submission_event)

      expect(Notification.where(notifiable: article, action: "OpiniReview").pluck(:user_id)).to eq([author.id])
      expect(enqueued_jobs.select { |j| j["job_class"] == "ActionMailer::MailDeliveryJob" }).to be_empty
    end

    it "keeps the query count independent of the number of reviewers" do
      event = submission_event
      create_list(:user, 3, :admin)
      count = 0
      counter = ->(*, payload) { count += 1 unless payload[:name] == "SCHEMA" }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { described_class.deliver(event) }

      expect(count).to be < 60
    end
  end

  describe ".enqueue" do
    it "enqueues the worker for submission events only after enabling" do
      event = submission_event
      Opini::ReviewReviewerNotifyWorker.jobs.clear

      expect { described_class.enqueue(event) }
        .to change(Opini::ReviewReviewerNotifyWorker.jobs, :size).by(1)
    end

    it "does not enqueue when the flag is off" do
      event = submission_event
      opini_remove_review_flag!

      expect { described_class.enqueue(event) }.not_to change(Opini::ReviewReviewerNotifyWorker.jobs, :size)
    end

    it "never raises" do
      allow(Opini::ReviewReviewerNotifyWorker).to receive(:perform_async).and_raise(StandardError, "redis down")

      expect { described_class.enqueue(submission_event) }.not_to raise_error
    end
  end

  describe ".mark_read" do
    it "marks reviewer notifications read after a final decision" do
      described_class.deliver(submission_event)
      Opini::Review::Approve.call(admin, article)

      expect(rows.pluck(:read).uniq).to eq([true])
    end
  end
end
