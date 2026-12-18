require "rails_helper"

RSpec.describe Opini::HeaderBanner do
  def banner(attrs = {})
    create(:billboard, { placement_area: "header_banner", approved: true, published: true }.merge(attrs))
  end

  before { Rails.cache.clear }

  describe ".billboards" do
    it "returns only approved, published header_banner billboards" do
      live = banner
      banner(approved: false)
      banner(published: false)
      create(:billboard, placement_area: "sidebar_left", approved: true, published: true)

      expect(described_class.billboards(user_signed_in: false)).to eq([live])
    end

    it "excludes expired billboards" do
      live = banner
      expired = banner
      expired.update_columns(expires_at: 1.hour.ago)

      expect(described_class.billboards(user_signed_in: false)).to eq([live])
    end

    it "filters by display_to according to the sign-in state" do
      all = banner(display_to: :all)
      out = banner(display_to: :logged_out)
      inn = banner(display_to: :logged_in)

      expect(described_class.billboards(user_signed_in: false)).to contain_exactly(all, out)
      expect(described_class.billboards(user_signed_in: true)).to contain_exactly(all, inn)
    end

    it "orders by priority desc, updated_at desc, id desc" do
      old = banner(priority: false)
      priority = banner(priority: true)
      newer = banner(priority: false)
      old.update_columns(updated_at: 3.days.ago)
      newer.update_columns(updated_at: 1.day.ago)
      priority.update_columns(updated_at: 5.days.ago)
      tie_a = banner(priority: false)
      tie_b = banner(priority: false)
      same_time = 12.hours.ago
      tie_a.update_columns(updated_at: same_time)
      tie_b.update_columns(updated_at: same_time)

      expect(described_class.billboards(user_signed_in: false))
        .to eq([priority, tie_b, tie_a, newer, old])
    end

    it "caps the list at 8" do
      10.times { banner }
      expect(described_class.billboards(user_signed_in: false).size).to eq(8)
    end

    it "returns nothing when billboards are disabled by ENV" do
      banner
      allow(ApplicationConfig).to receive(:[]).and_call_original
      allow(ApplicationConfig).to receive(:[]).with("DISABLE_BILLBOARDS").and_return("yes")

      expect(described_class.billboards(user_signed_in: false)).to eq([])
      expect(described_class.any?).to be(false)
    end
  end

  describe ".any?" do
    it "is false without a live header_banner billboard" do
      create(:billboard, placement_area: "sidebar_left", approved: true, published: true)
      expect(described_class.any?).to be(false)
    end

    it "is true with a live billboard of any display_to" do
      banner(display_to: :logged_in)
      expect(described_class.any?).to be(true)
    end

    it "caches the answer briefly" do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      expect(described_class.any?).to be(false)
      banner
      expect(described_class.any?).to be(false)
      Rails.cache.delete(described_class::CACHE_KEY)
      expect(described_class.any?).to be(true)
    end
  end
end
