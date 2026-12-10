require "rails_helper"

# Sprint 1B (review UI/UX staging): bahasa, alt gambar, a11y sisa.
RSpec.describe "Opini Sprint 1B" do
  def doc
    Nokogiri::HTML(response.body)
  end

  let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }
  let(:author) { create(:user, twitter_username: nil) }
  let(:tricky_title) { %(Ada "kutip" & 'apostrof' lain) }

  before do
    Rails.cache.clear
    Opini::Setup.call(io: StringIO.new)
    FeatureFlag.disable(:opini_editor)
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(true)
    allow(FeatureFlag).to receive(:enabled?).with(:opini_article).and_return(true)
    allow(Settings::UserExperience).to receive_messages(home_feed_minimum_score: 0, index_minimum_score: 0)
  end

  describe "alt gambar kartu dan hero" do
    it "uses the article title as alt for card and hero images (escaped by the template)" do
      article = create(:article, user: author, title: tricky_title, score: 10, tags: slugs.first)
      article.update_columns(main_image: "https://example.com/gambar.png", published_at: 1.hour.ago)
      get root_path
      alts = doc.css("img.opini-card__image, img.opini-pick__image").pluck("alt")
      expect(alts).not_to be_empty
      expect(alts.uniq).to eq([tricky_title])
      expect(response.body).not_to include(%(alt="#{tricky_title}"))
    end

    it "keeps decorative author avatars with an empty alt (the name is right beside them)" do
      create(:article, user: author, score: 10, tags: slugs.first)
      get root_path
      avatars = doc.css("img.opini-card__avatar")
      expect(avatars).not_to be_empty
      expect(avatars.pluck("alt").uniq).to eq([""])
    end
  end

  describe "halaman baca" do
    def make_article(body)
      create(:article, user: author, title: "Esai Gambar", score: 10, tags: slugs.first,
                       body_markdown: "---\ntitle: Esai Gambar\npublished: true\ntags: #{slugs.first}\n---\n\n#{body}")
    end

    it "fills empty body image alts with the title and keeps existing ones" do
      article = make_article("Pembuka\n\n![](https://example.com/a.png)\n\n![Foto sungai](https://example.com/b.png)")
      get article.path
      alts = doc.css("#article-body img").pluck("alt")
      expect(alts).to include("Esai Gambar", "Foto sungai")
      expect(alts).not_to include("")
    end

    it "does not touch the body image alts when the opini article flag is off" do
      allow(FeatureFlag).to receive(:enabled?).with(:opini_article).and_return(false)
      article = make_article("Pembuka\n\n![](https://example.com/a.png)")
      get article.path
      expect(doc.css("#article-body img").pluck("alt")).not_to include("Esai Gambar")
    end

    it "gives the cover an alt based on the title" do
      article = make_article("Isi")
      article.update_columns(main_image: "https://example.com/cover.png", main_image_height: 420)
      get article.path
      expect(doc.at_css("img.crayons-article__cover__image")["alt"]).to include("Esai Gambar")
    end
  end

  describe "panel moderasi" do
    let(:trusted) { create(:user, :trusted) }
    let(:article) { create(:article, user: author) }

    it "renders the actions panel without the site navigation (it loads inside an iframe)" do
      sign_in trusted
      get "#{article.path}/actions_panel"
      expect(response).to have_http_status(:ok)
      expect(doc.at_css("body.hidden-shell")).to be_present
      expect(doc.at_css("#topbar")).to be_nil
      expect(doc.at_css("#opini-channel-bar")).to be_nil
    end

    it "renders the flag label from the locale instead of CSS content" do
      sign_in trusted
      get "#{article.path}/actions_panel"
      label = doc.at_css("button.reaction-vomit-button span:not(.vomit-checkmark)")
      expect(label.text.strip).to eq(I18n.t("views.moderations.actions.flag_to_admins"))
    end

    it "keeps the site navigation on normal pages" do
      get root_path
      expect(doc.at_css("#topbar")).to be_present
      expect(doc.at_css("body.hidden-shell")).to be_nil
    end
  end

  describe "tautan Algolia di top bar" do
    it "renders no empty link when the branding is off" do
      allow(Settings::General).to receive(:display_algolia_branding).and_return(false)
      get root_path
      expect(doc.css("a.crayons-header--search-brand-indicator")).to be_empty
    end

    it "renders a labelled link when the branding is on" do
      allow(Settings::General).to receive(:display_algolia_branding).and_return(true)
      get root_path
      link = doc.at_css("a.crayons-header--search-brand-indicator")
      expect(link).to be_present
      expect(link["aria-label"]).to eq(I18n.t("views.search.powered_by"))
    end
  end

  describe "logo halaman masuk" do
    it "adds width, height, and async decoding to the registration logo" do
      allow(Settings::General).to receive_messages(
        resized_logo: "https://example.com/logo-kecil.png",
        original_logo: "https://example.com/logo.png",
        resized_logo_aspect_ratio: "160 / 80",
      )
      get "/enter"
      logo = doc.at_css("img.registration__logo")
      expect(logo).to be_present
      expect(logo["width"]).to eq("160")
      expect(logo["height"]).to eq("80")
      expect(logo["decoding"]).to eq("async")
    end
  end

  describe "pencarian" do
    it "labels the submit button from the locale" do
      get search_path(q: "ai")
      buttons = doc.css("button[type=submit][aria-label]")
      expect(buttons.pluck("aria-label").uniq).to eq([I18n.t("core.search")])
    end
  end

  describe "kunci locale untuk JS" do
    let(:new_core_keys) do
      %w[
        search_term subscribe subscribed unsubscribe subscription_preferences subscription_options
        subscription_target_comments subscription_target_thread subscription_target_top_level
        subscription_target_author subscription_short_comments subscription_short_thread block unblock
        filter filter_by_tag all_tags reading_list_title reading_list_empty reading_list_filter_label
        reply reply_placeholder reply_submit reply_dismiss reply_sent like_label comment_edit
        comment_delete see_more number_of_comments no_results_match subscription_done
        something_went_wrong block_confirm comment_copy_link_label comment_settings_label
      ]
    end

    it "defines every new core key in en, id, fr, and pt" do
      %w[en id fr pt].each do |loc|
        core = YAML.load_file(Rails.root.join("config/locales/#{loc}.yml")).dig(loc, "core")
        expect(new_core_keys - core.keys).to be_empty, "locale #{loc} kehilangan kunci core"
      end
    end

    it "sends the core translations (incl. the new keys) in the page payload" do
      get root_path
      payload = JSON.parse(doc.at_css("#i18n-translations")["data-translations"])
      core = payload.values.first["core"]
      expect(new_core_keys - core.keys).to be_empty
    end

    it "has Indonesian values (not the English copy) for the visible reader strings" do
      id_core = YAML.load_file(Rails.root.join("config/locales/id.yml")).dig("id", "core")
      en_core = YAML.load_file(Rails.root.join("config/locales/en.yml")).dig("en", "core")
      %w[search_term subscribe unsubscribe block filter_by_tag reading_list_empty reply see_more].each do |key|
        expect(id_core[key]).to be_present
        expect(id_core[key]).not_to eq(en_core[key])
      end
    end
  end
end
