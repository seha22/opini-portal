require "rails_helper"

# Fork Opini Portal (UX6): kesiapan rilis (aksesibilitas, performa, SEO teknis).
RSpec.describe "Opini UX6 kesiapan rilis" do
  let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }
  let(:author) { create(:user, twitter_username: nil) }

  def doc
    Nokogiri::HTML(response.body)
  end

  def publish(title, user: author)
    article = build(:article, user: user, body_markdown: "Isi tulisan #{title}.", with_main_image: false,
                              with_tags: false)
    article.assign_attributes(title: title, published: true, tag_list: slugs.first)
    article.save!
    article.update_columns(main_image: "https://example.test/cover-#{article.id}.jpg")
    article
  end

  before do
    Rails.cache.clear
    Opini::Setup.call(io: StringIO.new)
    FeatureFlag.disable(:opini_editor)
    allow(FeatureFlag).to receive(:enabled?).and_call_original
  end

  describe "meta description halaman masuk (SEO)" do
    it "renders a non-empty meta description on /enter and /enter?state=new-user" do
      ["/enter", "/enter?state=new-user"].each do |path|
        get path
        expect(response).to have_http_status(:ok)
        description = doc.at_css("meta[name='description']")
        expect(description).to be_present
        expect(description["content"]).to include(Settings::Community.community_name)
        expect(description["content"]).not_to include("Translation missing", "translation missing")
      end
    end
  end

  describe "logo header (CLS)" do
    it "adds width and height from the stored aspect ratio without changing the style attribute" do
      Settings::General.resized_logo = "https://example.test/logo.png"
      Settings::General.set_resized_logo_aspect_ratio("200 / 50")
      get "/enter"
      logo = doc.at_css("img.site-logo__img")
      expect(logo["width"]).to eq("200")
      expect(logo["height"]).to eq("50")
      expect(logo["style"]).to include("aspect-ratio: 200 / 50")
    end

    it "omits width and height when the ratio is unknown" do
      Settings::General.resized_logo = "https://example.test/logo.png"
      Settings::General.set_resized_logo_aspect_ratio(nil)
      get "/enter"
      logo = doc.at_css("img.site-logo__img")
      expect(logo).to be_present
      expect(logo["width"]).to be_nil
      expect(logo["height"]).to be_nil
    end
  end

  describe "urutan heading di kanal" do
    it "uses h2 (not h3) for the sidebar card headings under the h1" do
      tag = Tag.find_by!(name: slugs.first)
      tag.update!(wiki_body_markdown: "Tentang kanal ini.", rules_markdown: "Aturan kanal.")
      get "/t/#{tag.name}"
      expect(response).to have_http_status(:ok)
      expect(doc.css("aside.side-bar h3").size).to eq(0)
      expect(doc.css("aside.side-bar header.crayons-card__header h2.crayons-subtitle-3")).not_to be_empty
    end
  end

  describe "nama aksesibel tombol aksi artikel (WCAG 2.5.3)" do
    it "does not set aria-label on the drawer, comment, and reading-list buttons" do
      article = publish("Uji Aksesibilitas")
      get article.path
      expect(response).to have_http_status(:ok)
      %w[reaction-drawer-trigger reaction-butt-comment reaction-butt-readinglist].each do |id|
        button = doc.at_css("##{id}")
        expect(button).to be_present, "##{id} hilang"
        expect(button["aria-label"]).to be_nil, "##{id} masih punya aria-label"
        expect(button.at_css("[class*='tooltip__content']").text.strip).not_to be_empty
      end
      expect(response.body).not_to include('aria-label="reaction-drawer-trigger"')
    end

    it "keeps aria-label on the category reaction buttons inside the drawer" do
      article = publish("Uji Kategori")
      get article.path
      labels = doc.css(".reaction-drawer button[aria-label]").size
      expect(labels).to be >= 1
    end
  end

  describe "gambar LCP kartu" do
    it "loads the first profile card eagerly with fetchpriority high and the rest lazily" do
      allow(FeatureFlag).to receive(:enabled?).with(:opini_profile).and_return(true)
      publish("Tulisan Pertama")
      publish("Tulisan Kedua")
      get "/#{author.username}"
      images = doc.css(".opini-feed__list img.opini-card__image")
      expect(images.size).to eq(2)
      expect(images.first["loading"]).to eq("eager")
      expect(images.first["fetchpriority"]).to eq("high")
      expect(images.last["loading"]).to eq("lazy")
      expect(images.last["fetchpriority"]).to be_nil
      expect(images.pluck("decoding").uniq).to eq(["async"])
      expect(images.map { |img| [img["width"], img["height"]] }.flatten).to all(be_present)
    end

    it "keeps the home hero image eager with high priority" do
      allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(true)
      article = publish("Tulisan Sorotan")
      article.update_columns(score: 50, featured: true)
      get root_path
      hero = doc.css("img.opini-card__image").first
      expect(hero).to be_present
      expect(hero["loading"]).to eq("eager")
      expect(hero["fetchpriority"]).to eq("high")
    end
  end

  describe "CSS aksesibilitas" do
    it "ships the UX6 stylesheet partial (underline for in-text links, focus outline, contrast token)" do
      css = Rails.root.join("app/assets/stylesheets/opini/_a11y.scss").read
      expect(css).to include("text-decoration: underline", "outline: 2px solid var(--focus)",
                             "color: var(--card-color-secondary)")
      expect(Rails.root.join("app/assets/stylesheets/views.scss").read).to include("@import 'opini/a11y'")
    end
  end
end
