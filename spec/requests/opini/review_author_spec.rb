require "rails_helper"

# Fork Opini Portal (F7b): tampilan penulis (dasbor, pratinjau draf, payload editor, tarik ajuan).
RSpec.describe "Opini review author views" do
  let(:author) { create(:user) }
  let(:admin) { create(:user, :admin, name: "Peninjau Rahasia") }
  let(:internal) { "CATATAN-INTERNAL-JANGAN-BOCOR" }

  before do
    opini_create_channels!
    opini_enable_review!
  end

  after { opini_remove_review_flag! }

  it "membuka kembali pilihan jadwal di editor v2 untuk draf yang sebelumnya terbit" do
    article = create(:unpublished_article, user: author, tag_list: opini_review_channel)
    article.update_columns(published: true, published_at: 2.days.ago, nth_published_by_author: 1)
    Opini::Review::ReturnToDraft.call(admin, article, reason_codes: ["sumber_kurang"], note: opini_valid_note)
    article.reload
    sign_in author
    get "#{article.path}/edit"

    data = JSON.parse(Nokogiri::HTML(response.body).at_css("[data-article]")["data-article"])
    expect(data.fetch("published_at")).to be_nil
    expect(article.reload.published_at).to be_present
  end

  describe "dashboard badge" do
    before { sign_in author }

    it "labels waiting, revision-needed and rejected drafts" do
      waiting = opini_submitted_article(author, title: "Tulisan Menunggu")
      revise = opini_submitted_article(author, title: "Tulisan Revisi")
      reject = opini_submitted_article(author, title: "Tulisan Ditolak")
      Opini::Review::RequestRevision.call(admin, revise, reason_codes: %w[lainnya], note: opini_valid_note)
      Opini::Review::Reject.call(admin, reject, reason_codes: %w[lainnya], note: opini_valid_note)
      get "/dashboard"
      html = Nokogiri::HTML(response.body)

      statuses = %w[menunggu_tinjauan perlu_revisi ditolak].map { |s| html.css("[data-review-status='#{s}']").size }
      expect(statuses).to eq([1, 1, 1])
      badge = html.at_css("[data-review-status='menunggu_tinjauan']")
      expect(badge.text).to include(I18n.t("opini.review.status.menunggu_tinjauan"))
      expect(waiting).to be_present
    end

    it "shows nothing for plain drafts and published posts" do
      opini_remove_review_flag! # artikel terbit sebelum gerbang aktif
      create(:article, user: author)
      opini_enable_review!
      Article.create!(user: author, title: "Draf Biasa", body_markdown: "Isi.", published: false)
      get "/dashboard"

      expect(response.body).not_to include("data-review-status")
    end

    it "shows nothing when the flag is off" do
      opini_submitted_article(author)
      opini_remove_review_flag!
      get "/dashboard"

      expect(response.body).not_to include("data-review-status")
    end

    it "loads the review rows with one query for the whole page" do
      3.times { opini_submitted_article(author) }
      queries = []
      callback = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?('FROM "article_reviews"') }
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { get "/dashboard" }

      expect(queries.size).to be <= 1
    end
  end

  describe "draft preview banner" do
    let(:article) { opini_submitted_article(author) }
    let(:preview_path) { "#{article.path}?preview=#{article.password}" }

    it "is shown to the owner and the page is not cacheable" do
      sign_in author
      get preview_path

      expect(response).to have_http_status(:ok)
      banner = Nokogiri::HTML(response.body).at_css(".opini-review__preview-banner")
      expect(banner["data-review-status"]).to eq("menunggu_tinjauan")
      expect(response.headers["Cache-Control"]).to include("no-store")
    end

    it "tells the owner a revision was requested" do
      Opini::Review::RequestRevision.call(admin, article, reason_codes: %w[lainnya], note: opini_valid_note)
      sign_in author
      get preview_path

      expect(response.body).to include("data-review-status=\"perlu_revisi\"")
    end

    it "is hidden from other signed-in users and anonymous visitors who hold the preview link" do
      article
      sign_in create(:user)
      get preview_path
      expect(response.body).not_to include("opini-review__preview-banner")

      sign_out :user
      get preview_path
      expect(response.body).not_to include("opini-review__preview-banner")
    end

    it "is not rendered when the flag is off" do
      article
      opini_remove_review_flag!
      sign_in author
      get preview_path

      expect(response.body).not_to include("opini-review__preview-banner")
    end
  end

  describe "editor payload (data-opini-editor)" do
    def editor_config
      JSON.parse(Nokogiri::HTML(response.body).at_css("main#main-content")["data-opini-editor"])
    end

    before do
      FeatureFlag.enable(:opini_editor)
      sign_in author
    end

    after { FeatureFlag.remove(:opini_editor) if FeatureFlag.exist?(:opini_editor) }

    it "marks a new writer as gated on a fresh article" do
      get "/new"

      expect(editor_config["review"]).to include("required" => true, "status" => "draf")
    end

    it "mengirim status tinjauan tanpa mengaktifkan bidang F4" do
      FeatureFlag.remove(:opini_editor)
      get "/new"

      expect(editor_config.keys).to eq(["review"])
      expect(editor_config["review"]).to include("required" => true)
    end

    it "carries status, latest note and history, without internal data or reviewer identity" do
      article = opini_submitted_article(author)
      Opini::Review::RequestRevision.call(admin, article, reason_codes: %w[sumber_kurang], note: opini_valid_note,
                                                          internal_note: internal)
      get "#{article.path}/edit"
      review = editor_config["review"]

      expect(review).to include("status" => "perlu_revisi", "required" => true)
      expect(review["latest"]["note"]).to eq(opini_valid_note)
      expect(response.body).not_to include(internal)
      expect(editor_config.to_json).not_to include(internal, admin.name, admin.username)
    end

    it "has no review key when the review flag is off" do
      opini_remove_review_flag!
      get "/new"

      expect(editor_config["review"]).to be_nil
    end

    it "membatasi payload riwayat untuk pemilik tulisan" do
      article = opini_submitted_article(author)
      sign_in admin
      get "#{article.path}/edit"

      expect(response).to have_http_status(:ok)
      expect(editor_config).not_to have_key("review")
    end

    it "is not required for graduated writers" do
      author.add_role(Opini::Review::TRUST_ROLE)
      get "/new"

      expect(editor_config["review"]["required"]).to be(false)
    end
  end
end
