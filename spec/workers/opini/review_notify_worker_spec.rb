require "rails_helper"

# Fork Opini Portal (F7b)
RSpec.describe Opini::ReviewNotifyWorker, type: :worker do
  let(:author) { create(:user) }
  let(:article) { opini_submitted_article(author) }

  before do
    opini_create_channels!
    opini_enable_review!
  end

  after { opini_remove_review_flag! }

  it "delivers the notification for the event" do
    event = article.opini_review_events.order(:id).last

    expect { described_class.new.perform(event.id) }
      .to change { Notification.where(user_id: author.id, action: "OpiniReview").count }.by(1)
  end

  it "does nothing for an unknown event id" do
    expect { described_class.new.perform(0) }.not_to raise_error
  end

  it "uses a low-priority queue" do
    expect(described_class.get_sidekiq_options["queue"].to_s).to eq("low_priority")
  end
end
