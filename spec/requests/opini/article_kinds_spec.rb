require "rails_helper"

RSpec.describe "Opini article kinds" do
  let(:user) { create(:user) }
  let(:flag) { :opini_article_kinds }
  let(:origin) { create(:published_article, title: "Tulisan asal") }
  let(:params_v2) { { title: "Tulisan baru", bodyMarkdown: "Isi tulisan baru.", published: true } }

  after do
    %i[opini_article_kinds opini_review opini_article opini_home opini_editor].each do |name|
      FeatureFlag.remove(name) if FeatureFlag.exist?(name)
    end
  end

  def editor_kinds
    node = Nokogiri::HTML(response.body).at_css("main[data-opini-editor]")
    JSON.parse(node["data-opini-editor"])["kinds"] if node
  end

  it "ignores kind fields and response prefill while disabled" do
    sign_in user
    get "/new", params: { source_id: origin.id }
    expect(editor_kinds).to be_nil

    post "/articles", params: { article: params_v2.merge(opiniKind: "fakta", opiniRespondsToId: origin.id) }, as: :json
    expect(response).to have_http_status(:ok)
    expect(Article.find(response.parsed_body["id"]).opini_kind).to be_nil
  end

  it "prefills only public originals and saves the v2 metadata" do
    draft = create(:unpublished_article)
    user.setting.update!(editor_version: "v1")
    origin
    FeatureFlag.enable(flag)
    sign_in user

    get "/new", params: { source_id: origin.id }
    expect(editor_kinds.fetch("origin")).to eq("id" => origin.id.to_s, "title" => "Tulisan asal")
    editor = Nokogiri::HTML(response.body).at_css("main[data-version]")
    expect(editor["data-version"]).to eq("v2")
    expect(JSON.parse(editor["data-article"])["body_markdown"]).to be_blank

    get "/new", params: { source_id: draft.id }
    expect(editor_kinds["origin"]).to be_nil

    post "/articles", params: {
      article: params_v2.merge(opiniKind: "fakta", opiniSources: "Catatan lapangan", opiniRespondsToId: origin.id)
    }, as: :json
    expect(response).to have_http_status(:ok)
    article = Article.find(response.parsed_body["id"])
    expect(article).to have_attributes(published: true, opini_kind: "fakta", opini_sources: "Catatan lapangan",
                                       opini_responds_to_id: origin.id)

    put "/articles/#{article.id}", params: { article: { published: true, opiniRespondsToId: nil } }, as: :json
    expect(response).to have_http_status(:ok)
    expect(article.reload.opini_responds_to_id).to be_nil
  end

  it "validates in Indonesian before accepting a submission for F7 review" do
    FeatureFlag.enable(flag)
    FeatureFlag.enable(:opini_review)
    sign_in user

    allow(Settings::UserExperience).to receive(:default_locale).and_return("id")
    post "/articles", params: { article: params_v2 }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body["base"]).to include("Pilih jenis tulisan sebelum menerbitkan.")

    post "/articles", params: { article: params_v2.merge(opiniKind: "fakta") }, as: :json
    expect(response).to have_http_status(:ok)
    article = Article.find(response.parsed_body["id"])
    expect(article).to have_attributes(published: false, opini_kind: "fakta", opini_unverified: true)
    expect(article.opini_review).to be_menunggu_tinjauan

    admin = create(:user, :admin)
    result = Opini::Review::Approve.call(admin, article, digest: Opini::Review.digest(article))
    expect(result).to be_success
    expect(article.reload.published?).to be(true)
  end

  it "shows escaped sources, kind labels, and only five direct, public replies" do
    allow(Settings::UserExperience).to receive(:default_locale).and_return("id")
    origin.update!(opini_kind: "opini")
    sources = "https://example.com/data\n<script>rujukan</script>\njavascript:alert(1)"
    published_at = 1.day.ago
    replies = Array.new(6) do |index|
      create(:published_article, :past, user: user, title: "Tanggapan #{index + 1}", body_markdown: "Isi tanggapan.",
                                        past_published_at: published_at + index.hours, opini_kind: "fakta",
                                        opini_responds_to_id: origin.id, opini_sources: sources)
    end
    create(:unpublished_article, opini_responds_to_id: origin.id)
    create(:published_article, opini_responds_to_id: replies.last.id)
    FeatureFlag.enable(flag)
    FeatureFlag.enable(:opini_article)

    get replies.last.path
    document = Nokogiri::HTML(response.body)
    expect(document.at_css(".opini-kind").text).to eq("Fakta")
    links = document.css(".opini-kind-sources a")
    expect(links.map { |link| link.attributes.values_at("href", "rel").map(&:value) })
      .to eq([["https://example.com/data", "nofollow ugc noopener"]])
    expect(document.at_css(".opini-kind-sources").text).to include("<script>rujukan</script>")
    expect(document.at_css(".opini-kind-origin a")["href"]).to eq(origin.path)
    expect(document.at_css(".opini-kind-respond")["href"]).to eq("/new?source_id=#{replies.last.id}")

    sign_in user
    get origin.path
    document = Nokogiri::HTML(response.body)
    expect(document.at_css(".opini-kind-respond")["href"]).to eq("/new?source_id=#{origin.id}")
    paths = document.css(".opini-kind-replies li a").pluck("href")
    expect(paths).to eq(replies.last(5).reverse.map(&:path))
    expect(document.at_css(".opini-kind-replies h2").text).to include("6")
  end

  it "invites guests to write the first response and remembers the origin for sign-in" do
    allow(Settings::UserExperience).to receive(:default_locale).and_return("id")
    origin
    FeatureFlag.enable(flag)

    get origin.path
    discussion = Nokogiri::HTML(response.body).at_css(".opini-kind-replies")
    expect(discussion.at_css("h2").text).to eq("Tanggapan")
    write_link = discussion.at_css(".opini-kind-respond")
    expect(write_link.text).to eq("Tulis tanggapan")
    expect(write_link["href"]).to eq("/new?source_id=#{origin.id}")

    get write_link["href"]
    expect(request.session["user_return_to"]).to eq(write_link["href"])
    expect(editor_kinds).to be_nil
  end

  it "shows only public replies with author metadata and hides the origin after unpublishing" do
    origin
    reply = create(:published_article, opini_responds_to_id: origin.id)
    create(:published_article, opini_responds_to_id: origin.id, archived: true)
    FeatureFlag.enable(flag)

    get origin.path
    document = Nokogiri::HTML(response.body)
    expect(document.css(".opini-kind-replies li a").pluck("href")).to eq([reply.path])
    metadata = document.at_css(".opini-kind-reply-meta")
    expect(metadata.text).to include(reply.user.name)
    expect(metadata.at_css("time")["datetime"]).to eq(reply.published_at.utc.iso8601)
    expect(response.headers["Surrogate-Key"].split).to include(reply.user.profile_identity_record_key)

    get reply.path
    keys = response.headers["Surrogate-Key"].split
    expect(keys).to include(origin.record_key, origin.user.profile_identity_record_key)

    origin.update!(published: false)
    get reply.path
    expect(response.body).not_to include("opini-kind-origin")
  end

  it "shows the unverified note only when the flag is enabled" do
    article = create(:published_article, opini_kind: "fakta", opini_unverified: true)
    get article.path
    expect(response.body).not_to include("opini-kind-warning")

    FeatureFlag.enable(flag)
    get article.path
    expect(response.body).to include("opini-kind-warning")
  end

  it "allows API clients to publish a fact and update its sources" do
    api_secret = create(:api_secret, user: user)
    headers = { "api-key" => api_secret.secret, "Accept" => "application/vnd.forem.api-v1+json" }
    FeatureFlag.enable(flag)

    post "/api/articles", headers: headers, as: :json, params: {
      article: { title: "Laporan API", body_markdown: "Isi laporan API.", published: true,
                 opini_kind: "fakta" }
    }
    expect(response).to have_http_status(:created)
    article = Article.find(response.parsed_body["id"])
    expect(article).to have_attributes(opini_kind: "fakta", opini_unverified: true)

    put "/api/articles/#{article.id}", headers: headers, as: :json, params: {
      article: { opini_unverified: false, opini_sources: "Catatan lapangan" }
    }
    expect(response).to have_http_status(:ok)
    expect(article.reload).to have_attributes(opini_sources: "Catatan lapangan", opini_unverified: false)
  end

  describe "unverified fact label (UX2)" do
    before do
      allow(Settings::UserExperience).to receive(:default_locale).and_return("id")
      FeatureFlag.enable(:opini_home)
      FeatureFlag.enable(:opini_article)
    end

    def kind_labels
      Nokogiri::HTML(response.body).css(".opini-kind").map(&:text)
    end

    it "labels unverified facts on the article page and the homepage card, keeping the sources warning" do
      FeatureFlag.enable(flag)
      article = create(:published_article, featured: true, opini_kind: "fakta", opini_unverified: true)

      get article.path
      expect(kind_labels).to include("Fakta · Belum terverifikasi")
      expect(response.body).to include("opini-kind--unverified", "opini-kind-warning")

      get "/"
      expect(kind_labels).to include("Fakta · Belum terverifikasi")
    end

    it "keeps 'Fakta' for verified facts and the other kinds unchanged" do
      FeatureFlag.enable(flag)
      fact = create(:published_article, opini_kind: "fakta", opini_sources: "Catatan lapangan")
      get fact.path
      expect(kind_labels).to eq(["Fakta"])
      expect(response.body).not_to include("opini-kind--unverified")

      opinion = create(:published_article, opini_kind: "opini")
      get opinion.path
      expect(Nokogiri::HTML(response.body).at_css(".opini-kind").text).to eq("Opini")
      expect(response.body).not_to include("opini-kind--unverified")
    end

    it "renders no label for articles without a kind" do
      article = create(:published_article) # artikel lama tanpa jenis, dibuat sebelum flag menyala
      FeatureFlag.enable(flag)
      get article.path
      expect(kind_labels).to be_empty
    end

    it "renders no label while the flag is off" do
      article = create(:published_article, featured: true, opini_kind: "fakta", opini_unverified: true)
      get article.path
      expect(response.body).not_to include("opini-kind--unverified")
      get "/"
      expect(response.body).not_to include('class="opini-kind ')
    end
  end

  it "shows article kinds on the editorial homepage" do
    create(:published_article, featured: true, opini_kind: "fiksi")
    FeatureFlag.enable(:opini_home)
    get "/"
    expect(response.body).not_to include('class="opini-kind ')

    FeatureFlag.enable(flag)
    get "/"
    expect(Nokogiri::HTML(response.body).at_css(".opini-card .opini-kind--fiksi")).to be_present
  end
end
