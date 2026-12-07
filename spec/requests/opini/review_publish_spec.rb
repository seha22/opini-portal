require "rails_helper"

# Fork Opini Portal (F7a): gerbang tinjauan lewat jalur publish web dan API.
RSpec.describe "Opini review publish gate" do
  let(:author) { create(:user) }
  let(:article_attrs) do
    { title: "Opini #{SecureRandom.hex(3)}", body_markdown: "Isi tulisan opini.",
      tag_list: "#{opini_review_channel}, topik", published: true }
  end

  before do
    opini_create_channels!
    opini_enable_review!
  end

  after { opini_remove_review_flag! }

  describe "web editor" do
    before { sign_in author }

    it "POST /articles stores a new writer's post as a draft waiting for review" do
      post "/articles", params: { article: article_attrs }, as: :json

      expect(response).to have_http_status(:ok)
      article = Article.last
      expect(article.published).to be(false)
      expect(response.parsed_body["current_state_path"]).to include("?preview=")
      expect(article.opini_review).to be_menunggu_tinjauan
    end

    it "PUT /articles/:id stages publishing a draft" do
      draft = Article.create!(article_attrs.merge(user: author, published: false))

      put "/articles/#{draft.id}", params: { article: { published: true }, format: :json }

      expect(response).to have_http_status(:ok)
      expect(draft.reload.published).to be(false)
      expect(draft.opini_review).to be_menunggu_tinjauan
    end

    it "PUT /articles/:id answers 422 for a rejected post" do
      draft = Article.create!(article_attrs.merge(user: author, published: false))
      Opini::ArticleReview.create!(article: draft, author: author, state: "ditolak", submitted_at: 1.day.ago)

      put "/articles/#{draft.id}", params: { article: { published: true }, format: :json }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include(I18n.t("opini.review.errors.rejected"))
      expect(draft.reload.published).to be(false)
    end

    it "publishes directly for an admin" do
      author.add_role(:admin)
      post "/articles", params: { article: article_attrs }, as: :json
      expect(Article.last.published).to be(true)
    end

    it "behaves like upstream when the flag is off" do
      opini_remove_review_flag!
      post "/articles", params: { article: article_attrs }, as: :json
      expect(Article.last.published).to be(true)
      expect(Opini::ArticleReview.count).to eq(0)
    end
  end

  describe "API v1" do
    let(:api_secret) { create(:api_secret, user: author) }
    let(:headers) do
      { "api-key" => api_secret.secret, "Accept" => "application/vnd.forem.api-v1+json",
        "content-type" => "application/json" }
    end
    let(:api_attrs) do
      { title: article_attrs[:title], body_markdown: article_attrs[:body_markdown],
        tags: [opini_review_channel, "topik"], published: true }
    end

    it "POST /api/articles answers 201 but keeps the post unpublished with a pending review" do
      post api_articles_path, params: { article: api_attrs }.to_json, headers: headers

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["published_at"]).to be_nil # respons show tidak memuat kolom `published`
      expect(Article.last.published).to be(false)
      expect(Article.last.opini_review).to be_menunggu_tinjauan
    end

    it "POST /api/articles with front matter `published: true` is captured" do
      body = "---\ntitle: Opini front matter\npublished: true\ntags: #{opini_review_channel}\n---\n\nIsi tulisan."
      post api_articles_path, params: { article: { body_markdown: body } }.to_json, headers: headers

      expect(response).to have_http_status(:created)
      expect(Article.last.published).to be(false)
      expect(Article.last.opini_review).to be_menunggu_tinjauan
    end

    it "PUT /api/articles/:id stages publishing a draft" do
      draft = Article.create!(article_attrs.merge(user: author, published: false))

      put api_article_path(draft.id), params: { article: { published: true } }.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["published_at"]).to be_nil
      expect(draft.reload.published).to be(false)
      expect(draft.opini_review).to be_menunggu_tinjauan
    end

    it "PUT /api/articles/:id answers 422 for a rejected post" do
      draft = Article.create!(article_attrs.merge(user: author, published: false))
      Opini::ArticleReview.create!(article: draft, author: author, state: "ditolak", submitted_at: 1.day.ago)

      put api_article_path(draft.id), params: { article: { published: true } }.to_json, headers: headers

      expect(response).to have_http_status(:unprocessable_entity)
      expect(draft.reload.published).to be(false)
    end

    it "publishes directly for a graduated writer" do
      author.add_role(Opini::Review::TRUST_ROLE)

      post api_articles_path, params: { article: api_attrs }.to_json, headers: headers

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["published_at"]).to be_present
      expect(Article.last.published).to be(true)
    end
  end
end
