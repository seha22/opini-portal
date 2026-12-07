require "rails_helper"

RSpec.describe Opini::Review::Approve do
  include ActiveSupport::Testing::TimeHelpers

  let(:author) { create(:user) }
  let(:admin) { create(:user, :admin) }
  let(:article) { opini_submitted_article(author) }

  before do
    opini_create_channels!
    opini_enable_review!
  end

  after { opini_remove_review_flag! }

  it "publishes through Articles::Updater and records the decision" do
    result = described_class.call(admin, article, digest: Opini::Review.digest(article))

    expect(result).to be_success
    article.reload
    expect(article.published).to be(true)
    expect(article.published_at).to be_within(1.minute).of(Time.current)
    expect(article.nth_published_by_author).to eq(1)
    expect(article.opini_review).to have_attributes(state: "disetujui", reviewer_id: admin.id)
    expect(article.opini_review.reviewed_at).to be_present
    expect(article.opini_review_events.order(:id).pluck(:kind, :actor_id).last).to eq(["disetujui", admin.id])
  end

  it "lets Articles::PublishWorker notify the author's followers like a normal publish" do
    follower = create(:user)
    follower.follow(author)

    described_class.call(admin, article, digest: nil)

    sidekiq_perform_enqueued_jobs do
      Articles::PublishWorker.new.perform
    end
    expect(Notification.where(user: follower, notifiable: article, action: "Published")).to exist
  end

  it "enqueues the upstream spam check that runs on publish" do
    sidekiq_assert_enqueued_with(job: Articles::HandleSpamWorker) do
      described_class.call(admin, article, digest: nil)
    end
  end

  it "keeps a future requested schedule" do
    at = 3.days.from_now.change(usec: 0)
    scheduled = opini_submitted_article(author, published_at: at)

    described_class.call(admin, scheduled, digest: nil)

    scheduled.reload
    expect(scheduled.published).to be(true)
    expect(scheduled.published_at).to eq(at)
    expect(Opini::Review.status_for(scheduled)).to eq(:terjadwal)
  end

  it "publishes now when the requested schedule has passed" do
    scheduled = opini_submitted_article(author, published_at: 1.hour.from_now)
    travel_to 2.hours.from_now do
      described_class.call(admin, scheduled, digest: nil)
      expect(scheduled.reload.published_at).to be_within(1.minute).of(Time.current)
    end
  end

  it "can mark the article as featured (Pilihan)" do
    described_class.call(admin, article, digest: nil, feature: true)
    expect(article.reload.featured).to be(true)
  end

  it "rejects a stale digest (article edited after the reviewer opened it)" do
    digest = Opini::Review.digest(article)
    article.update!(body_markdown: "Isi diubah setelah peninjau membuka halaman.")

    result = described_class.call(admin, Article.find(article.id), digest: digest)

    expect(result).not_to be_success
    expect(result.code).to eq(:stale)
    expect(article.reload.published).to be(false)
  end

  it "refuses reviewers without permission" do
    result = described_class.call(create(:user, :trusted), article, digest: nil)
    expect(result.code).to eq(:forbidden)
    expect(article.reload.published).to be(false)
  end

  it "refuses articles that are not pending" do
    article.opini_review.update!(state: "perlu_revisi")
    expect(described_class.call(admin, article, digest: nil).code).to eq(:not_pending)
  end

  it "returns a friendly error when the author's update rate limit is hit" do
    limiter = instance_double(RateLimitChecker)
    allow(limiter).to receive(:check_limit!).and_raise(RateLimitChecker::LimitReached.new(30))
    allow(RateLimitChecker).to receive(:new).and_return(limiter)

    result = described_class.call(admin, article, digest: nil)

    expect(result.code).to eq(:rate_limited)
    expect(article.reload.published).to be(false)
    expect(article.opini_review).to be_menunggu_tinjauan
  end

  it "still reports success when graduation fails after the approval was committed" do
    allow(Opini::Review::Trust).to receive(:maybe_graduate!).and_raise(ActiveRecord::StatementInvalid, "putus")
    allow(Rails.logger).to receive(:error)

    result = described_class.call(admin, article, digest: nil)

    expect(result).to be_success
    expect(article.reload.published).to be(true)
    expect(Rails.logger).to have_received(:error).with(/graduasi/)
  end

  it "graduates the author after the third approval" do
    2.times { described_class.call(admin, opini_submitted_article(author), digest: nil) }
    author.update_columns(created_at: 2.days.ago)
    expect(Opini::Review.role_names(author)).not_to include("opini_trusted_writer")

    described_class.call(admin, article, digest: nil)

    expect(Opini::Review.role_names(author)).to include("opini_trusted_writer")
  end
end
