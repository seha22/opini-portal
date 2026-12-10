require "rails_helper"

RSpec.describe Opini::ArticleMeta do
  let(:flag) { :opini_article_kinds }
  let(:draft) { create(:unpublished_article) }

  after { FeatureFlag.remove(flag) if FeatureFlag.exist?(flag) }

  it "allows publication without metadata when the flag is off" do
    expect(draft.update(published: true)).to be(true)
  end

  it "requires a kind on first publication and after returning to draft" do
    legacy = create(:published_article)
    FeatureFlag.enable(flag)

    expect(draft.update(published: true)).to be(false)
    expect(legacy.update(title: "Judul baru")).to be(true)
    expect(legacy.update(published: false)).to be(true)
    expect(legacy.update(published: true)).to be(false)
    expect(legacy.update(published: true, opini_kind: "pengalaman")).to be(true)
    expect(legacy.update(opini_kind: "")).to be(false)
  end

  it "publishes facts without sources and marks them as unverified" do
    FeatureFlag.enable(flag)

    expect(draft.update(published: true, opini_kind: "fakta", opini_sources: "  \n")).to be(true)
    expect(draft.reload).to be_opini_unverified
  end

  it "still rejects an explicit unverified declaration alongside sources" do
    FeatureFlag.enable(flag)

    expect(draft.update(opini_kind: "fakta")).to be(true)
    expect(draft.update(published: true, opini_unverified: true)).to be(true)
    expect(draft.update(opini_sources: "Rujukan tertulis")).to be(false)
    expect(draft.update(opini_sources: "Rujukan tertulis", opini_unverified: false)).to be(true)
  end

  it "allows a source to be added to a regular fact draft without changing a verification flag" do
    FeatureFlag.enable(flag)

    draft.update!(opini_kind: "fakta")

    expect(draft.reload).not_to be_opini_unverified
    expect(draft.update(opini_sources: "https://example.com/source")).to be(true)
  end

  it "bounds source lines and rejects unknown kinds" do
    FeatureFlag.enable(flag)

    expect(draft.update(opini_kind: "unknown")).to be(false)
    expect(draft.update(opini_kind: "fiksi", opini_sources: "x" * 501)).to be(false)
    expect(draft.update(opini_sources: Array.new(21, "x").join("\n"))).to be(false)
    expect(draft.update(opini_sources: Array.new(20, "x" * 500).join("\n"))).to be(true)
  end

  it "rejects NUL in sources and normalizes a nullable unverified input" do
    FeatureFlag.enable(flag)

    expect(draft.update(opini_kind: "fakta", opini_sources: "Catatan\u0000lapangan")).to be(false)
    expect(draft.update(opini_sources: "Catatan lapangan", opini_unverified: nil)).to be(true)
    expect(draft.reload.opini_unverified).to be(false)
    expect(draft.update(opini_kind: "opini", opini_unverified: true)).to be(true)
    expect(draft.reload.opini_unverified).to be(false)
  end

  it "accepts only public origins and rejects self-references and malformed IDs" do
    origin = create(:published_article)
    private_origin = create(:unpublished_article)
    FeatureFlag.enable(flag)

    expect(draft.update(opini_responds_to_id: draft.id)).to be(false)
    expect(draft.update(opini_responds_to_id: private_origin.id)).to be(false)
    expect(draft.update(opini_responds_to_id: "#{origin.id}x")).to be(false)
    expect(draft.update(opini_responds_to_id: origin.id)).to be(true)
    origin.destroy!
    expect(draft.reload.opini_responds_to_id).to be_nil
  end
end
