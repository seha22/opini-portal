require "rails_helper"

RSpec.describe "Opini editor" do
  let(:user) { create(:user) }
  let(:channel) { Opini::Channels.slugs.first }
  let(:other_channel) { Opini::Channels.slugs.second }

  def stub_flag(enabled)
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_editor).and_return(enabled)
  end

  def create_params(**overrides)
    { article: { title: "Esai uji editor", body_markdown: "Isi esai uji.", tag_list: channel,
                 published: "true" }.merge(overrides) }
  end

  # Gaya editor v2: tanpa front matter; title/published pabrik bersifat transient, jadi diisi manual.
  def make_article(**attrs)
    article = build(:article, user: user, body_markdown: attrs.delete(:body_markdown) || "Awal tulisan.",
                              with_main_image: false, with_tags: false)
    article.assign_attributes({ title: "Esai #{SecureRandom.hex(3)}", published: true }.merge(attrs))
    article.tap(&:save!)
  end

  def editor_main
    Nokogiri::HTML(response.body).at_css("main#main-content")
  end

  before { sign_in user }

  describe "persisting the new fields" do
    before { stub_flag(false) }

    it "saves the caption and curator note sent by the v2 editor (camelCase payload)" do
      post "/articles", params: create_params(mainImageCaption: "Foto: Dina / Antara", curatorNote: "Mohon cek angka.")
      article = Article.find(response.parsed_body["id"])
      expect(article.main_image_caption).to eq("Foto: Dina / Antara")
      expect(article.curator_note).to eq("Mohon cek angka.")
    end

    it "updates them through PUT and clears the caption when blank" do
      article = make_article(body_markdown: "Awal.", main_image_caption: "Lama")
      put "/articles/#{article.id}", params: { article: { main_image_caption: "", curator_note: "Catatan baru" } }
      article.reload
      expect(article.main_image_caption).to be_nil
      expect(article.curator_note).to eq("Catatan baru")
    end

    it "uses the lead typed by the author as the description and falls back to the body when blank" do
      post "/articles", params: create_params(description: "Lead tulisan saya.")
      expect(Article.find(response.parsed_body["id"]).description).to eq("Lead tulisan saya.")

      post "/articles", params: create_params(title: "Esai tanpa lead", description: "")
      expect(Article.find(response.parsed_body["id"]).description).to include("Isi esai uji")
    end
  end

  describe "main channel validation through the controller" do
    it "rejects publishing without a channel when the flag is on, with an Indonesian message" do
      stub_flag(true)
      post "/articles", params: create_params(tag_list: "komunitas")
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body["base"]).to include(I18n.t("views.opini.editor.errors.channel_required"))
    end

    it "publishes with a channel as the first tag, and saves a draft without one" do
      stub_flag(true)
      post "/articles", params: create_params(tag_list: "#{channel}, komunitas")
      expect(response).to have_http_status(:ok)
      expect(Article.find(response.parsed_body["id"]).cached_tag_list_array.first).to eq(channel)

      post "/articles", params: create_params(title: "Draf tanpa kanal", tag_list: "komunitas", published: "false")
      expect(response).to have_http_status(:ok)
    end

    it "does not require a channel when the flag is off" do
      stub_flag(false)
      post "/articles", params: create_params(tag_list: "komunitas")
      expect(response).to have_http_status(:ok)
    end

    it "rejects more than 4 tags in total (channel + 3 extra)" do
      stub_flag(true)
      post "/articles", params: create_params(tag_list: "#{channel}, a, b, c, d")
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "the editor page" do
    let(:draft) do
      make_article(published: false, body_markdown: "Awal tulisan.", description: "Lead manual saya.",
                   main_image_caption: "Foto: Rani", curator_note: "Untuk kurator.")
    end

    def data_article
      JSON.parse(editor_main["data-article"])
    end

    def opini_config
      JSON.parse(editor_main["data-opini-editor"])
    end

    it "keeps the stock editor untouched when the flag is off" do
      stub_flag(false)
      get "#{draft.path}/edit"
      expect(response).to have_http_status(:ok)
      expect(editor_main["data-opini-editor"]).to be_nil
      expect(response.body).not_to include("Untuk kurator.")
    end

    it "never adds the new columns to the stock data-article JSON, even with the flag on" do
      stub_flag(true)
      get "#{draft.path}/edit"
      expect(data_article.keys).not_to include("main_image_caption", "curator_note", "description")
    end

    it "passes the config (channels from tag names, limits, Indonesian labels) when the flag is on" do
      stub_flag(true)
      get "#{draft.path}/edit"
      config = opini_config
      expect(config["channels"].pluck("slug")).to eq(Opini::Channels.slugs)
      expect(config["limits"]).to include("caption" => 200, "lead" => 200, "curator_note" => 500, "extra_tags" => 3)
      expect(config["labels"]["save_draft"]).to eq(I18n.t("views.opini.editor.save_draft"))
      expect(config["labels"]["channel_label"]).to be_present
    end

    it "sends the author's own caption, note and manual lead to the editor, but not an auto-generated lead" do
      stub_flag(true)
      get "#{draft.path}/edit"
      expect(opini_config["article"]).to include("main_image_caption" => "Foto: Rani",
                                                 "curator_note" => "Untuk kurator.",
                                                 "description" => "Lead manual saya.")

      auto = make_article(published: false, description: nil,
                          body_markdown: "Paragraf pertama yang menjadi lead otomatis.")
      get "#{auto.path}/edit"
      expect(opini_config["article"]["description"]).to be_nil
    end
  end

  describe "forcing the rich (v2) editor when the flag is on" do
    let(:yaml_markdown) do
      "---\ntitle: Judul dari YAML\npublished: false\ntags: #{channel}, ekonomi\n" \
        "description: Lead YAML\n---\n\nIsi artikel di bawah front matter."
    end
    let(:legacy) do
      build(:article, user: user, body_markdown: yaml_markdown, with_main_image: false, with_tags: false)
        .tap(&:save!)
    end

    before { user.setting.update!(editor_version: :v1) }

    it "uses v2 for new articles despite a v1 preference when the flag is on" do
      stub_flag(true)
      get "/new"
      expect(editor_main["data-version"]).to eq("v2")
      expect(editor_main["data-opini-editor"]).to be_present
    end

    it "honours the v1 preference for new articles when the flag is off" do
      stub_flag(false)
      get "/new"
      expect(editor_main["data-version"]).to eq("v1")
    end

    it "opens a front-matter article in v2 with the body stripped of the YAML block" do
      stub_flag(true)
      get "#{legacy.path}/edit"
      expect(editor_main["data-version"]).to eq("v2")
      json = JSON.parse(editor_main["data-article"])
      expect(json["title"]).to eq("Judul dari YAML")
      expect(json["cached_tag_list"]).to include(channel)
      expect(json["body_markdown"]).to eq("Isi artikel di bawah front matter.")
      expect(json["body_markdown"]).not_to include("---", "title:")
      expect(JSON.parse(editor_main["data-opini-editor"])["article"]["description"]).to eq("Lead YAML")
    end

    it "does not write to the database on GET" do
      stub_flag(true)
      legacy
      expect { get "#{legacy.path}/edit" }.not_to(change { legacy.reload.body_markdown })
    end

    it "keeps upstream behaviour for front-matter articles when the flag is off" do
      stub_flag(false)
      get "#{legacy.path}/edit"
      expect(editor_main["data-version"]).to eq("v1")
      expect(JSON.parse(editor_main["data-article"])["body_markdown"]).to eq(yaml_markdown)
    end

    it "sends the body untouched when the front matter cannot be parsed, still in v2" do
      stub_flag(true)
      legacy
      error = Psych::SyntaxError.new("f", 1, 1, 0, "x", "y")
      allow(ContentRenderer.front_matter_parser).to receive(:call).and_raise(error)
      get "#{legacy.path}/edit"
      expect(editor_main["data-version"]).to eq("v2")
      expect(JSON.parse(editor_main["data-article"])["body_markdown"]).to eq(yaml_markdown)
    end

    it "hides the editor chooser in settings when the flag is on and shows it when off" do
      stub_flag(true)
      get "/settings/customization"
      expect(response.body).not_to include("users_setting[editor_version]")
      stub_flag(false)
      get "/settings/customization"
      expect(response.body).to include("users_setting[editor_version]")
    end
  end

  describe "the curator note stays private" do
    let(:article) do
      make_article(tag_list: channel, body_markdown: "Isi publik.", curator_note: "RAHASIA-KURATOR")
    end

    before { stub_flag(true) }

    it "is shown read-only on the admin article detail page" do
      sign_out user
      sign_in create(:user, :super_admin)
      get admin_article_path(article.id)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("RAHASIA-KURATOR",
                                       CGI.escapeHTML(I18n.t("views.opini.admin.curator_note.title")))
    end

    it "is absent from the public article page, the feed and the public API" do
      article.update_columns(published: true, score: 10)
      get article.path
      expect(response.body).not_to include("RAHASIA-KURATOR")
      get "/api/articles", headers: { "Accept" => "application/vnd.forem.api-v1+json" }
      expect(response.body).not_to include("RAHASIA-KURATOR")
      get "/api/articles/#{article.id}", headers: { "Accept" => "application/vnd.forem.api-v1+json" }
      expect(response.body).not_to include("RAHASIA-KURATOR")
      get "/stories/feed", headers: { "Accept" => "application/json" }
      expect(response.body).not_to include("RAHASIA-KURATOR")
    end
  end
end
