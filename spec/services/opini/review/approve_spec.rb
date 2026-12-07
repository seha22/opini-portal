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

  it "memakai jadwal baru dari penulis untuk artikel yang dikembalikan ke draf" do
    returned = create(:unpublished_article, user: author, tag_list: opini_review_channel)
    original_time = 2.days.ago.change(usec: 0)
    returned.update_columns(published: true, published_at: original_time, nth_published_by_author: 1)
    Opini::Review::ReturnToDraft.call(admin, returned, reason_codes: ["sumber_kurang"], note: opini_valid_note)
    returned.reload
    scheduled_time = 3.days.from_now.change(usec: 0)

    Articles::Updater.call(author, returned, { published: true, published_at: scheduled_time })

    expect(returned.reload).not_to be_published
    expect(returned.published_at).to eq(original_time)
    expect(returned.opini_review.requested_published_at).to eq(scheduled_time)

    expect(described_class.call(admin, returned)).to be_success
    expect(returned.reload.published_at).to eq(scheduled_time)
    expect(Opini::Review.status_for(returned)).to eq(:terjadwal)
  end

  it "menerbitkan kembali draf v2 sekarang jika jadwal ajuan ulang terlewati" do
    returned = create(:unpublished_article, user: author, tag_list: opini_review_channel)
    returned.update_columns(published: true, published_at: 2.days.ago, nth_published_by_author: 1)
    Opini::Review::ReturnToDraft.call(admin, returned, reason_codes: ["sumber_kurang"], note: opini_valid_note)
    Articles::Updater.call(author, returned.reload, { published: true, published_at: 1.hour.from_now })

    travel 2.hours do
      expect(described_class.call(admin, returned)).to be_success
      expect(returned.reload.published_at).to be_within(1.second).of(Time.current)
      expect(Opini::Review.status_for(returned)).to eq(:terbit)
    end
  end

  it "menerbitkan kembali tulisan v1 sekarang jika jadwal dari front matter terlewati" do
    returned = create(:unpublished_article, user: author, tag_list: opini_review_channel)
    returned.update_columns(published: true, published_at: 2.days.ago, nth_published_by_author: 1)
    Opini::Review::ReturnToDraft.call(admin, returned, reason_codes: ["sumber_kurang"], note: opini_valid_note)
    scheduled_time = 1.hour.from_now.change(usec: 0)
    markdown = <<~MARKDOWN
      ---
      title: Tinjauan ulang: tulisan v1
      published: true
      published_at: "#{scheduled_time.iso8601}" # jadwal penulis
      ---

      Isi yang sudah diperbaiki.
    MARKDOWN
    returned.reload.update!(body_markdown: markdown)
    expect(returned.opini_review.requested_published_at).to eq(scheduled_time)

    travel 2.hours do
      expect(described_class.call(admin, returned)).to be_success
      expect(returned.reload.published_at).to be_within(1.second).of(Time.current)
      expect(returned.body_markdown).not_to include(scheduled_time.iso8601)
      expect(returned.body_markdown).to include("# jadwal penulis")
      opini_remove_review_flag!
      expect(returned.update(body_markdown: "#{returned.body_markdown}\nKoreksi kecil.")).to be(true)
    end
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
