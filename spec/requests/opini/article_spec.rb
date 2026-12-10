require "rails_helper"

RSpec.describe "Opini article page" do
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
    Nokogiri::HTML(response.body)
  end

  before do
    Rails.cache.clear
    slugs.each { |slug| create(:tag, name: slug, supported: true) }
  end

  context "when the opini_article flag is off" do
    before { set_flag(false) }

    it "renders the stock Forem article page untouched" do
      get article.path
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("opini-article")
      expect(response.body).not_to include("opini-share")
      expect(doc.at_css("article#article-show-container")).to be_present
      expect(response.body).to include("twitter:creator")
    end

    it "does not render the Opini cover figure, caption, or header follow button" do
      article.update_columns(main_image_caption: "Foto: Rani")
      get article.path
      expect(doc.at_css("figure.opini-cover")).to be_nil
      expect(response.body).not_to include("Foto: Rani")
      expect(response.body).not_to include("opini-header-follow")
    end
  end

  context "when the opini_article flag is on" do
    before { set_flag(true) }

    it "marks the article and shows the channel badge linking to the channel tag" do
      get article.path
      expect(response).to have_http_status(:ok)
      expect(doc.at_css("article#article-show-container.opini-article")).to be_present
      # UX4 (T-05): kanal tampil di breadcrumb (bukan lagi badge kicker), tidak dua kali.
      expect(doc.at_css(".opini-kicker__badge")).to be_nil
      crumb = doc.css(".opini-breadcrumb a").last
      expect(URI(crumb["href"]).path).to eq("/t/#{slugs.first}")
      expect(doc.at_css(".opini-kicker__read").text).to match(/\d+/)
    end

    it "has a single share area in the footer and only a small Bagikan jump link under the title" do
      get article.path
      expect(doc.css(".opini-share").size).to eq(1)
      expect(doc.at_css(".opini-article-footer .opini-share--footer#bagikan")).to be_present
      expect(doc.at_css(".crayons-article__header__meta .opini-share-jump a")["href"]).to eq("#bagikan")
    end

    it "gives the share block a unique heading id referenced by its aria-labelledby" do
      get article.path
      ids = doc.css("[id]").pluck("id")
      expect(ids.size).to eq(ids.uniq.size)
      doc.css(".opini-share").each { |b| expect(doc.css("##{b['aria-labelledby']}").size).to eq(1) }
    end

    it "renders the WhatsApp share link safely and the copy button once, with an aria-live status" do
      get article.path
      links = doc.css(".opini-share__button--whatsapp")
      expect(links.size).to eq(1)
      expect(doc.css("[data-opini-copy-link]").pluck("data-url")).to eq([article_url(article)])
      expect(doc.css(".opini-share [data-opini-copy-status][aria-live]").size).to eq(1)
      link = links.first
      expect(link["href"]).to start_with("https://wa.me/?text=")
      expect(CGI.unescape(link["href"])).to include("Esai Uji Coba", article_url(article))
      expect(link["target"]).to eq("_blank")
      expect(link["rel"]).to eq("noopener noreferrer")
    end

    it "renders the author box with bio, profile link, and other posts by the author" do
      author.profile.update!(summary: "Penulis lepas soal ekonomi.")
      other = create(:article, user: author, title: "Tulisan Lain Penulis", score: 5)
      get article.path
      box = doc.at_css(".opini-author")
      expect(box.text).to include(author.name, "Penulis lepas soal ekonomi.")
      expect(box.at_css("a.opini-author__profile")["href"]).to eq("/#{author.username}")
      expect(box.css(".opini-card--compact .opini-card__link").map(&:text)).to eq([other.title])
    end

    it "renders a neutral bio fallback and a hidden owner prompt when the author has no bio (UX5)" do
      get article.path
      box = doc.at_css(".opini-author")
      expect(box.at_css(".opini-author__bio").text).to include(I18n.t("views.opini.article.author.no_bio"))
      prompt = box.at_css("a[data-opini-owner-id]")
      expect(prompt["data-opini-owner-id"]).to eq(author.id.to_s)
      expect(prompt["href"]).to eq("/settings/profile")
      expect(prompt.has_attribute?("hidden")).to be(true)
    end

    it "renders no owner prompt when the author has a bio (UX5)" do
      author.profile.update!(summary: "Penulis lepas soal ekonomi.")
      get article.path
      expect(doc.at_css(".opini-author [data-opini-owner-id]")).to be_nil
    end

    it "renders related articles from the same channel, excluding the article itself" do
      same = create(:article, title: "Sekanal", tags: slugs.first, score: 20)
      create(:article, title: "Beda Kanal", tags: slugs.second, score: 90)
      get article.path
      related = doc.css(".opini-related .opini-card__link").map(&:text)
      expect(related.first).to eq(same.title)
      expect(related).not_to include(article.title)
    end

    it "keeps the stock reactions, comments area, and drops the duplicate bottom content" do
      get article.path
      expect(doc.at_css("#action-space")).to be_present
      expect(doc.at_css("#comments")).to be_present
      expect(doc.at_css("#aync-bottom-content")).to be_nil
    end

    it "emits correct Open Graph and Twitter meta" do
      get article.path
      meta = ->(attr, name) { doc.at_css("meta[#{attr}='#{name}']")&.[]("content") }
      expect(meta.call("property", "og:type")).to eq("article")
      expect(meta.call("property", "og:title")).to include("Esai Uji Coba")
      expect(meta.call("property", "og:description")).to eq("Ringkasan esai uji.")
      expect(meta.call("name", "description")).to eq("Ringkasan esai uji.")
      expect(meta.call("name", "twitter:card")).to eq("summary_large_image")
    end

    it "uses the cover as og:image / twitter:image and sets article:* meta" do
      get article.path
      meta = ->(attr, name) { doc.at_css("meta[#{attr}='#{name}']")&.[]("content") }
      expect(meta.call("property", "og:image")).to eq("https://example.test/cover.jpg")
      expect(meta.call("name", "twitter:image")).to eq("https://example.test/cover.jpg")
      expect(meta.call("property", "article:published_time")).to be_present
      expect(meta.call("property", "article:author")).to end_with("/#{author.username}")
    end

    it "omits twitter:creator when the author has no Twitter handle" do
      get article.path
      expect(doc.at_css("meta[name='twitter:creator']")).to be_nil
    end

    it "includes twitter:creator when the author has one" do
      author.update_columns(twitter_username: "penulis_uji")
      get article.path
      expect(doc.at_css("meta[name='twitter:creator']")["content"]).to eq("@penulis_uji")
    end

    it "falls back to the site social image when there is no cover, and to a body excerpt for the description" do
      allow(Settings::General).to receive(:main_social_image).and_return("https://example.test/site.png")
      body = "---\ntitle: Tanpa Cover\npublished: true\n---\n\nParagraf awal yang menjadi cuplikan."
      plain = create(:article, user: author, main_image: nil, tags: slugs.first, body_markdown: body)
      plain.update_columns(description: "")
      get plain.path
      expect(doc.at_css("meta[property='og:image']")["content"]).to eq("https://example.test/site.png")
      expect(doc.at_css("meta[property='og:description']")["content"]).to include("Paragraf awal")
    end

    it "renders the cover as a figure with a figcaption for the caption, escaped" do
      article.update_columns(main_image_caption: "Foto: <b>Rani</b> / Antara")
      get article.path
      figure = doc.at_css("figure.opini-cover")
      expect(figure.at_css("img.crayons-article__cover__image")["alt"]).to eq("Cover image for Esai Uji Coba")
      expect(figure.at_css("figcaption.opini-cover__caption").text).to eq("Foto: <b>Rani</b> / Antara")
      expect(figure.at_css("figcaption b")).to be_nil
    end

    it "renders the cover without a figcaption when there is no caption" do
      get article.path
      expect(doc.at_css("figure.opini-cover img")).to be_present
      expect(doc.at_css("figcaption")).to be_nil
    end

    it "places the stock follow button in the author metadata of the header, without duplicate ids" do
      get article.path
      header_button = doc.at_css(".crayons-article__header__author .opini-header-follow button.follow-action-button")
      expect(header_button).to be_present
      expect(JSON.parse(header_button["data-info"])).to include("id" => author.id, "className" => "User")
      ids = doc.css("[id]").pluck("id")
      expect(ids.size).to eq(ids.uniq.size)
    end

    it "returns 404 for an unknown article" do
      expect { get "/#{author.username}/tidak-ada-xyz" }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "does not leak per-user data into the shared fragments" do
      get article.path
      anon_html = doc.at_css(".opini-article-footer").to_html
      sign_in create(:user)
      Rails.cache.clear
      get article.path
      expect(doc.at_css(".opini-article-footer").to_html.gsub(/\s+/, " "))
        .to eq(anon_html.gsub(/\s+/, " "))
    end
  end
end
