require "rails_helper"

# Akar masalah: `yield(:title)` di layout mengembalikan "" (bukan nil) saat halaman tidak
# memanggil `title`, sehingga fallback `title || community_name` tidak pernah jalan.
RSpec.describe "Judul halaman (<title>)" do
  def page_title
    Nokogiri::HTML(response.body).at_css("head title")&.text
  end

  before { allow(Settings::Community).to receive(:community_name).and_return("Portal Uji") }

  it "memakai nama situs pada beranda opini yang tidak memanggil title" do
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(true)
    get root_path
    expect(response).to have_http_status(:ok)
    expect(page_title).to eq("Portal Uji")
  end

  it "tetap memakai judul halaman bila halaman memanggil title" do
    article = create(:article, title: "Esai Judul Khusus")
    get article.path
    expect(page_title).to include("Esai Judul Khusus")
  end

  it "memakai nama situs pada halaman lain tanpa title (beranda bawaan Forem)" do
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(false)
    get root_path
    expect(response).to have_http_status(:ok)
    expect(page_title).to eq("Portal Uji")
  end
end
