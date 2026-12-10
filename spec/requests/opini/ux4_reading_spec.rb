require "rails_helper"

# Fork Opini Portal (UX4): halaman baca (dek, satu area bagikan, Diperbarui, breadcrumb)
# dan kartu editorial di kanal (T-07).
RSpec.describe "Opini UX4 halaman baca" do
  let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }
  let(:author) { create(:user, twitter_username: nil) }

  def doc
    Nokogiri::HTML(response.body)
  end

  def make_article(description: "Ringkasan buatan penulis.", title: "Esai Uji Coba", tags: nil,
                   body: "Isi paragraf pertama yang cukup panjang untuk uji.")
    tags ||= "#{slugs.first}, topikaktif"
    lines = ["---", "title: #{title}", "published: true"]
    lines << "description: #{description}" if description
    lines += ["tags: #{tags}", "---", "", body]
    create(:article, user: author, title: title, tags: tags, score: 10, body_markdown: lines.join("\n"))
  end

  before do
    Rails.cache.clear
    Opini::Setup.call(io: StringIO.new)
    FeatureFlag.disable(:opini_editor) # tanpa kewajiban memilih kanal (untuk artikel tanpa kanal)
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_article).and_return(true)
  end

  describe "dek (T-03)" do
    it "shows the author-written description under the title, escaped" do
      article = make_article(description: "Ringkasan &lt;b&gt; penulis")
      article.update_columns(description: "Ringkasan <b>tebal</b> penulis")
      get article.path
      dek = doc.at_css(".crayons-article__header__meta .opini-article__dek")
      expect(dek.text).to eq("Ringkasan <b>tebal</b> penulis")
      expect(dek.at_css("b")).to be_nil
      expect(dek.previous_element.name).to eq("h1")
    end

    it "does not show the auto-generated description (start of the body)" do
      article = make_article(description: nil, body: "Paragraf awal tulisan ini sama dengan potongan otomatis.")
      expect(article.description).to be_present
      get article.path
      expect(doc.at_css(".opini-article__dek")).to be_nil
    end

    it "does not show the fallback text when the body is empty" do
      article = make_article(description: nil)
      article.update_columns(description: I18n.t("models.article.a_post_by", user_name: author.name, locale: :id))
      get article.path
      expect(doc.at_css(".opini-article__dek")).to be_nil
    end

    it "does not show a blank description" do
      article = make_article
      article.update_columns(description: "  ")
      get article.path
      expect(doc.at_css(".opini-article__dek")).to be_nil
    end

    it "is not rendered when the opini_article flag is off" do
      allow(FeatureFlag).to receive(:enabled?).with(:opini_article).and_return(false)
      get make_article.path
      expect(response.body).not_to include("opini-article__dek")
    end
  end

  describe "single share area (UX-05c)" do
    it "renders WhatsApp, copy link, X, Facebook and LinkedIn once with safe external links" do
      article = make_article
      get article.path
      expect(doc.css(".opini-share").size).to eq(1)
      area = doc.at_css("#bagikan.opini-share--footer")
      expect(area.css("a.opini-share__button--whatsapp").size).to eq(1)
      expect(area.css("[data-opini-copy-link]").size).to eq(1)
      expect(area.at_css("[data-opini-copy-status][aria-live='polite'][role='status']")).to be_present
      externals = area.css("a[target='_blank']")
      expect(externals.size).to eq(4)
      externals.each do |link|
        expect(link["rel"]).to eq("noopener noreferrer")
        expect(link["aria-label"]).to be_present
        expect(CGI.unescape(link["href"])).to include(article_url(article))
      end
    end

    it "links X, Facebook and LinkedIn to their share endpoints" do
      get make_article.path
      hrefs = doc.css("#bagikan a[target='_blank']").pluck("href").join(" ")
      expect(hrefs).to include("x.com/intent/post", "facebook.com/sharer", "linkedin.com/sharing")
    end

    it "keeps only one #bagikan target and the jump link points at it" do
      get make_article.path
      expect(doc.css("#bagikan").size).to eq(1)
      expect(doc.css("a[href='#bagikan']").size).to eq(1)
    end
  end

  describe "Diperbarui (T-04)" do
    it "shows 'Diperbarui <tanggal>' with a time element when edited more than an hour after publishing" do
      article = make_article
      article.update_columns(published_at: 3.days.ago, edited_at: 1.day.ago)
      get article.path
      updated = doc.at_css(".opini-article__updated")
      expect(updated.text).to match(/\ADiperbarui \d/)
      expect(updated.at_css("time")["datetime"]).to eq(article.reload.edited_at.utc.iso8601)
      expect(response.body).not_to include("Diedit pada")
    end

    it "hides the marker when the edit is within an hour of publishing" do
      article = make_article
      article.update_columns(published_at: 3.days.ago, edited_at: 3.days.ago + 20.minutes)
      get article.path
      expect(doc.at_css(".opini-article__updated")).to be_nil
    end

    it "hides the marker when edited_at is blank" do
      article = make_article
      article.update_columns(edited_at: nil)
      get article.path
      expect(doc.at_css(".opini-article__updated")).to be_nil
    end
  end

  describe "breadcrumb (T-05)" do
    it "renders Beranda > Kanal > title and shows the channel only once" do
      article = make_article
      get article.path
      nav = doc.at_css("nav[aria-label='#{I18n.t('views.opini.article.breadcrumb.aria_label')}']")
      expect(nav.css("li").size).to eq(3)
      expect(nav.css("a").pluck("href")).to eq([URL.url("/"), URL.url("/t/#{slugs.first}")])
      current = nav.at_css("li[aria-current='page']")
      expect(current.text.strip).to eq("Esai Uji Coba")
      expect(current.at_css("a")).to be_nil
      expect(doc.css(".opini-kicker__badge")).to be_empty
      expect(doc.css(".crayons-article__header__meta a[href='/t/#{slugs.first}']").size).to eq(1)
    end

    it "falls back to Beranda > title when the article has no official channel" do
      get make_article(tags: "topikaktif").path
      expect(doc.css(".opini-breadcrumb li").size).to eq(2)
    end

    it "emits valid BreadcrumbList JSON-LD with safe escaping for signed-out visitors" do
      article = make_article(title: "Judul </script><b>x</b> & uji")
      get article.path
      scripts = doc.css("script[type='application/ld+json']").map { |s| JSON.parse(s.text) }
      data = scripts.detect { |d| d["@type"] == "BreadcrumbList" }
      expect(data["itemListElement"].pluck("position")).to eq([1, 2, 3])
      expect(data["itemListElement"].last["item"]).to eq(article_url(article))
      expect(data["itemListElement"].last["name"]).to include("</script>")
      expect(response.body).not_to include('"name":"Judul </script>')
    end

    it "does not render for the stock page when the flag is off" do
      allow(FeatureFlag).to receive(:enabled?).with(:opini_article).and_return(false)
      get make_article.path
      expect(response.body).not_to include("opini-breadcrumb")
    end
  end

  describe "channel page cards (T-07)" do
    let(:slug) { slugs.first }

    before do
      allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(true)
    end

    it "renders editorial cards instead of forum cards on an official channel" do
      article = make_article
      get "/t/#{slug}"
      expect(response).to have_http_status(:ok)
      expect(doc.css("[data-opini-channel-feed] article.opini-card").size).to eq(1)
      expect(doc.css(".crayons-story")).to be_empty
      expect(doc.at_css("[data-opini-channel-feed] a.opini-card__link")["href"]).to eq(article.path)
      expect(doc.at_css("#index-container")["data-disable-infinite-scroll"]).to eq("true")
    end

    it "disables infinite scroll for signed-in users too and skips the JS loading placeholder" do
      make_article
      sign_in create(:user)
      get "/t/#{slug}"
      expect(doc.at_css("#index-container")["data-disable-infinite-scroll"]).to eq("true")
      expect(doc.at_css("#loading-articles")).to be_nil
      expect(doc.css("article.opini-card").size).to eq(1)
    end

    it "offers a next-page link only when the page is full" do
      make_article
      get "/t/#{slug}"
      expect(doc.at_css(".opini-feed__more")).to be_nil

      stub_const("Stories::TaggedArticlesController::SIGNED_OUT_RECORD_COUNT", 1)
      get "/t/#{slug}"
      more = doc.at_css(".opini-feed__more a")
      expect(more["href"]).to eq("/t/#{slug}/page/2")
    end

    it "keeps the time filter in the next-page link" do
      make_article
      stub_const("Stories::TaggedArticlesController::SIGNED_OUT_RECORD_COUNT", 1)
      get "/t/#{slug}/top/week"
      expect(doc.at_css(".opini-feed__more a")["href"]).to eq("/t/#{slug}/top/week?page=2")
    end

    it "lists the same articles for signed-in and signed-out visitors on page 1 (3-month window)" do
      old = make_article(title: "Tulisan Lama")
      old.update_columns(published_at: 6.months.ago)
      make_article(title: "Tulisan Baru")
      get "/t/#{slug}"
      signed_out = doc.css(".opini-card__link").map(&:text)
      sign_in create(:user)
      get "/t/#{slug}"
      expect(doc.css(".opini-card__link").map(&:text)).to eq(signed_out)
      expect(signed_out).not_to include("Tulisan Lama")
    end

    it "keeps forum cards on non-channel tags and when the flag is off" do
      create(:tag, name: "bebas", supported: true)
      create(:article, user: author, tags: "bebas", score: 10)
      get "/t/bebas"
      expect(doc.css("[data-opini-channel-feed]")).to be_empty
      expect(doc.css(".crayons-story").size).to eq(1)

      allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(false)
      make_article
      get "/t/#{slug}"
      expect(doc.css("[data-opini-channel-feed]")).to be_empty
    end

    it "keeps the empty state for an empty channel" do
      get "/t/#{slugs.last}"
      expect(response).to have_http_status(:ok)
      expect(doc.at_css("[data-opini-channel-empty]")).to be_present
    end
  end
end
