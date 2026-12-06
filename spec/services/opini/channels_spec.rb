require "rails_helper"

RSpec.describe Opini::Channels do
  it "finds channels created after an empty lookup without waiting for the cache to expire" do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    expect(described_class.tag_ids).to be_empty

    tag = create(:tag, name: described_class.slugs.first)
    expect(described_class.tag_ids).to eq([tag.id])
  end
end
