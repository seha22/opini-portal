require "rails_helper"

# Fork Opini Portal (Sprint 2A): urutan header baca (judul, penulis, lalu cover), font isi artikel,
# sidebar kanan dihapus, satu kartu penulis, tombol Tulis sekunder.
RSpec.describe "Opini Sprint 2A halaman baca" do
  let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }
  let(:author) { create(:user, twitter_username: nil) }
  let(:front_matter) do
    ["---", "title: Esai Uji Coba", "published: true", "description: Ringkasan esai uji.",
     "tags: #{slugs.first}, topikaktif", "---", "", "Isi paragraf."].join("\n")
  end
  let(:article) do
    create(:article, user: author, title: "Esai Uji Coba", tags: "#{slugs.first}, topikaktif", score: 10,
                     main_image: "https://example.test/cover.jpg", body_markdown: front_matter)
  end

  def set_flag(enabled)
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_article).and_return(enabled)
  end

  def doc
    @doc ||= Nokogiri::HTML(response.body)
  end

  def position(node)
    doc.xpath("//*").to_a.index(node)
  end

  before do
    Rails.cache.clear
    slugs.each { |slug| create(:tag, name: slug, supported: true) }
  end

  context "when the opini_article flag is on" do
    before { set_flag(true) }

    it "orders the header: breadcrumb, title, byline, then cover, all inside the header" do
      get article.path
      breadcrumb = doc.at_css(".opini-breadcrumb")
      h1 = doc.at_css("#main-title h1")
      byline = doc.at_css("#main-title .crayons-article__header__top")
      cover = doc.at_css("#main-title figure.opini-cover")
      expect([breadcrumb, h1, byline, cover]).to all(be_present)
      expect(position(breadcrumb)).to be < position(h1)
      # Urutan visual judul, penulis, cover dipastikan CSS order (lihat spec stylesheet di bawah).
      expect(position(byline)).to be < position(cover)
      expect(position(cover)).to be < position(doc.at_css("#article-body"))
    end

    it "renders exactly one cover, still alt-text'd and LCP friendly" do
      get article.path
      expect(doc.css("figure.opini-cover").size).to eq(1)
      expect(doc.css("img.crayons-article__cover__image").size).to eq(1)
      img = doc.at_css("img.crayons-article__cover__image")
      expect(img["alt"]).to be_present
      expect(img["fetchpriority"]).to eq("high")
      expect(img["width"]).to eq("1000")
      expect(img["height"]).to be_present
    end

    it "renders no cover figure when the article has no cover image" do
      article.update_columns(main_image: nil)
      get article.path
      expect(doc.at_css("figure.opini-cover")).to be_nil
      expect(doc.at_css("img.crayons-article__cover__image")).to be_nil
    end

    it "drops the right sidebar and its duplicate author card" do
      get article.path
      expect(doc.at_css(".crayons-layout__sidebar-right")).to be_nil
      expect(doc.at_css("#article-show-primary-sticky-nav")).to be_nil
      expect(doc.at_css(".crayons-layout--opini-article")).to be_present
      expect(doc.at_css(".crayons-layout__sidebar-left")).to be_present
    end

    it "keeps a single 'about the author' box with a link to the profile" do
      get article.path
      expect(doc.css("section.opini-author").size).to eq(1)
      expect(doc.css(".opini-author__profile").size).to eq(1)
      expect(doc.at_css(".opini-author__profile")["href"]).to eq(author.path)
      expect(doc.at_css(".opini-author .follow-action-button")).to be_present
    end

    it "loads the self-hosted font with a preload and never from Google Fonts" do
      get article.path
      link = doc.at_css("link[rel='preload'][as='font']")
      expect(link).to be_present
      expect(link["type"]).to eq("font/woff2")
      expect(link.has_attribute?("crossorigin")).to be(true)
      expect(link["href"]).to include("source-serif-4-latin-wght-normal")
      expect(link["href"]).not_to start_with("http")
      expect(response.body).not_to include("fonts.googleapis")
      expect(response.body).not_to include("fonts.gstatic")
    end
  end

  context "when the opini_article flag is off" do
    before { set_flag(false) }

    it "keeps the stock layout: cover before title, right sidebar present, no font preload" do
      get article.path
      expect(doc.at_css(".crayons-layout__sidebar-right")).to be_present
      expect(doc.at_css(".crayons-layout--opini-article")).to be_nil
      expect(doc.at_css("link[rel='preload'][as='font']")).to be_nil
      cover = doc.at_css("a.crayons-article__cover")
      expect(position(cover)).to be < position(doc.at_css("#main-title h1"))
    end
  end

  describe "stylesheet sources" do
    let(:typography) { Rails.root.join("app/assets/stylesheets/opini/_typography.scss").read }
    let(:article_css) { Rails.root.join("app/assets/stylesheets/opini/_article.scss").read }

    it "declares swap, variable weights and unicode-range for self-hosted Source Serif 4" do
      expect(typography).to include("font-family: 'Source Serif 4'")
      expect(typography.scan("font-display: swap").size).to be >= 3
      expect(typography).to include("font-weight: 200 900")
      expect(typography).to include("unicode-range")
      expect(typography).to include("font-url('opini/source-serif-4/source-serif-4-latin-wght-normal.woff2')")
      expect(typography).not_to match(%r{https?://})
    end

    it "styles the header 'Tulis' button as secondary (outline, not the full brand fill)" do
      expect(Rails.root.join("app/assets/stylesheets/opini/_a11y.scss").read)
        .to match(/#topbar \.opini-write-cta \{\s+--bg: transparent;/)
      expect(Rails.root.join("app/views/layouts/_top_bar.html.erb").read.scan("opini-write-cta mr-2").size).to eq(2)
    end

    it "orders header children visually: title(1) < byline(2) < cover(3) < the rest(5)" do
      expect(article_css).to match(/> h1 \{\s+order: 1;/)
      expect(article_css).to match(/> \.crayons-article__header__top \{\s+order: 2;/)
      expect(article_css).to match(/> \.opini-cover \{\s+order: 3;/)
    end

    it "sets the reading body to 18px (1.125rem) with line-height 1.7 and 45rem width" do
      expect(article_css).to include("font-size: 1.125rem")
      expect(article_css).to include("line-height: 1.7;")
      expect(article_css).to include("--opini-read-width: 45rem")
    end
  end
end
