require "rails_helper"

# Fork Opini Portal (UX2): label jenis tulisan memuat status verifikasi untuk Fakta.
RSpec.describe Opini::ArticleKindsHelper do
  let(:article_class) do
    Struct.new(:opini_kind, :opini_unverified, keyword_init: true) do
      def has_attribute?(*) = true
    end
  end

  def label_for(kind, unverified: false)
    I18n.with_locale(:id) do
      helper.opini_kind_label(article_class.new(opini_kind: kind, opini_unverified: unverified))
    end
  end

  it "shows 'Fakta · Belum terverifikasi' for unverified facts, as one span with a modifier" do
    node = Nokogiri::HTML.fragment(label_for("fakta", unverified: true)).at_css("span")
    expect(node.text).to eq("Fakta · Belum terverifikasi")
    expect(node["class"].split).to include("opini-kind", "opini-kind--fakta", "opini-kind--unverified")
  end

  it "shows plain 'Fakta' for verified facts" do
    node = Nokogiri::HTML.fragment(label_for("fakta")).at_css("span")
    expect(node.text).to eq("Fakta")
    expect(node["class"].split).not_to include("opini-kind--unverified")
  end

  it "leaves other kinds unchanged even if the flag column is true" do
    node = Nokogiri::HTML.fragment(label_for("opini", unverified: true)).at_css("span")
    expect(node.text).to eq("Opini")
    expect(node["class"]).not_to include("unverified")
  end

  it "renders no label without a kind" do
    expect(label_for(nil)).to be_nil
  end

  it "has the translation in every supported locale" do
    %i[id en fr pt].each do |locale|
      expect(I18n.t("opini.kinds.label_unverified", locale: locale, kind: "X", raise: true)).to include("X")
    end
  end
end
