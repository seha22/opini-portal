# Fork Opini Portal (OD-20): placement area header_banner.
require "rails_helper"

RSpec.describe Billboard do
  it "registers header_banner at the end of the allowed areas, aligned with the labels" do
    expect(described_class::ALLOWED_PLACEMENT_AREAS.last).to eq("header_banner")
    expect(described_class::ALLOWED_PLACEMENT_AREAS.size)
      .to eq(described_class::ALLOWED_PLACEMENT_AREAS_HUMAN_READABLE.size)
    expect(described_class.human_readable_placement_area("header_banner"))
      .to eq("Header Banner (Semua Halaman / Slideshow)")
  end

  it "is not a home, post or embedded placement" do
    expect(described_class::HOME_PAGE_PLACEMENTS).not_to include("header_banner")
    expect(described_class::CONTEXTUAL_PLACEMENTS).not_to include("header_banner")
    expect(described_class::EMBEDDED_PLACEMENTS).not_to include("header_banner")
  end

  it "is valid for in_house, community and external types" do
    organization = create(:organization)
    %w[in_house community external].each do |type_of|
      billboard = build(:billboard, placement_area: "header_banner", type_of: type_of, organization: organization)
      expect(billboard).to be_valid, "#{type_of}: #{billboard.errors.full_messages.to_sentence}"
    end
  end

  it "appears in the admin placement dropdown options" do
    options = ApplicationController.helpers.billboards_placement_area_options_array
    expect(options).to include(["Header Banner (Semua Halaman / Slideshow)", "header_banner"])
  end
end
