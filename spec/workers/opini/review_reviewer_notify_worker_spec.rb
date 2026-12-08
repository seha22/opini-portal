require "rails_helper"

# Fork Opini Portal (F7d)
RSpec.describe Opini::ReviewReviewerNotifyWorker, type: :worker do
  let(:author) { create(:user) }
  let(:article) { opini_submitted_article(author) }
  let(:admin) { create(:user, :admin) }

  before do
    admin
    opini_create_channels!
    opini_enable_review!
  end

  after { opini_remove_review_flag! }

  it "creates one notification per reviewer and stays idempotent on retry" do
    event = article.opini_review_events.order(:id).last

    scope = Notification.where(notifiable: article, action: Opini::Review::ReviewerNotifier::ACTION)

    2.times { described_class.new.perform(event.id) }

    expect(scope.where(user_id: admin.id).count).to eq(1)
    expect(scope.group(:user_id).count.values).to all(eq(1))
  end

  it "ignores unknown events" do
    expect { described_class.new.perform(0) }.not_to raise_error
  end

  it "is enqueued when an article is submitted" do
    expect { article }.to change(described_class.jobs, :size).by(1)
  end
end
