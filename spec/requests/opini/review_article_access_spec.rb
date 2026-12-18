require "rails_helper"

# Fork Opini Portal (OD-21): halaman tulisan yang menunggu tinjauan / perlu revisi / ditolak tidak boleh 404
# bagi penulis, co-author, dan peninjau berwenang; tetap 404 bagi orang lain (tanpa bocor password pratinjau).
RSpec.describe "Opini review article access (OD-21)" do
  let(:channel) { Opini::Setup::CHANNELS.first[:slug] }
  let(:other_channel) { Opini::Setup::CHANNELS.second[:slug] }
  let(:author) { create(:user) }
  let(:co_author) { create(:user) }
  let(:admin) { create(:user, :admin) }
  let(:super_admin) { create(:user, :super_admin) }
  let(:super_mod) { create(:user, :super_moderator) }
  let(:channel_mod) { opini_channel_moderator(channel) }
  let(:other_channel_mod) { opini_channel_moderator(other_channel) }
  let(:stranger) { create(:user) }
  let(:article) { opini_submitted_article(author, title: "Judul Rahasia OD21", tag_list: "#{channel}, topik") }
  let(:preview_path) { "#{article.path}?preview=#{article.password}" }

  before do
    opini_create_channels!
    opini_enable_review!
    article.update_columns(co_author_ids: [co_author.id])
  end

  after { opini_remove_review_flag! }

  def move_to(state)
    case state
    when "perlu_revisi"
      Opini::Review::RequestRevision.call(admin, article, reason_codes: %w[lainnya], note: opini_valid_note)
    when "ditolak"
      Opini::Review::Reject.call(admin, article, reason_codes: %w[lainnya], note: opini_valid_note)
    end
    article.reload
  end

  def expect_preview_redirect
    expect(response).to have_http_status(:found)
    expect(response.location).to end_with(preview_path)
    expect(response.headers["Cache-Control"]).to include("no-store")
  end

  def expect_hidden(path)
    expect { get path }.to raise_error(ActiveRecord::RecordNotFound)
  end

  %w[menunggu_tinjauan perlu_revisi ditolak].each do |state|
    describe "status #{state}" do
      before { move_to(state) }

      it "redirects the author to the preview, and renders it with the status banner" do
        sign_in author
        get article.path
        expect_preview_redirect

        follow_redirect!
        expect(response).to have_http_status(:ok)
        banner = Nokogiri::HTML(response.body).at_css(".opini-review__preview-banner")
        expect(banner["data-review-status"]).to eq(state)
        expect(banner.text).to include(I18n.t("opini.review.preview.edit"))
        expect(response.headers["Cache-Control"]).to include("no-store")
      end

      it "renders the preview for the author who already holds ?preview=" do
        sign_in author
        get preview_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("data-review-status=\"#{state}\"")
      end

      it "redirects and renders the preview for a co-author without an edit link" do
        sign_in co_author
        get article.path
        expect_preview_redirect

        follow_redirect!
        expect(response).to have_http_status(:ok)
        banner = Nokogiri::HTML(response.body).at_css(".opini-review__preview-banner")
        expect(banner["data-review-status"]).to eq(state)
        expect(banner.to_html).not_to include("#{article.path}/edit")
      end

      it "redirects and renders the preview for admin, super admin, super moderator and the channel moderator" do
        [admin, super_admin, super_mod, channel_mod].each do |reviewer|
          sign_in reviewer
          get article.path
          expect_preview_redirect

          follow_redirect!
          expect(response).to have_http_status(:ok)
          banner = Nokogiri::HTML(response.body).at_css(".opini-review__preview-banner")
          expect(banner["data-review-status"]).to eq(state)
          expect(banner["data-review-viewer"]).to eq("reviewer")
          expect(response.headers["Cache-Control"]).to include("no-store")
        end
      end

      it "links reviewers back to the review detail" do
        sign_in channel_mod
        get preview_path

        link = Nokogiri::HTML(response.body).at_css(".opini-review__preview-banner a")
        expect(link["href"]).to eq("/mod/tinjauan/#{article.id}")
      end

      it "keeps 404 for anonymous visitors, strangers and moderators of another channel" do
        expect_hidden(article.path)
        expect_hidden(preview_path.sub(article.password, "salah"))

        [stranger, other_channel_mod].each do |user|
          sign_in user
          expect_hidden(article.path)
          expect_hidden(preview_path.sub(article.password, "salah"))
        end
      end

      it "never redirects (so never leaks the preview password) for those who get 404" do
        sign_in stranger
        expect { get article.path }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end

  it "does not redirect the author-banner variant to reviewers viewing someone else's plain draft" do
    draft = Article.create!(user: author, title: "Draf Biasa", body_markdown: "Isi.", published: false)
    sign_in channel_mod
    expect_hidden(draft.path)
  end

  it "keeps plain drafts working: author redirected to preview without banner, others 404" do
    draft = Article.create!(user: author, title: "Draf Biasa", body_markdown: "Isi.", published: false)
    sign_in author
    get draft.path
    expect(response).to redirect_to("#{draft.path}?preview=#{draft.password}")
    follow_redirect!
    expect(response.body).not_to include("opini-review__preview-banner")

    sign_in stranger
    expect_hidden(draft.path)
  end

  it "keeps admin access to plain drafts (upstream behavior)" do
    draft = Article.create!(user: author, title: "Draf Biasa", body_markdown: "Isi.", published: false)
    sign_in admin
    get draft.path
    expect(response).to redirect_to("#{draft.path}?preview=#{draft.password}")
  end

  it "does not let reviewer rights apply when the article is not in an open review state" do
    article.update_columns(published: false)
    Opini::ArticleReview.where(article_id: article.id).delete_all
    sign_in channel_mod
    expect_hidden(article.path)
  end

  it "falls back to upstream behavior (404 for a channel moderator) when the review flag is off" do
    opini_remove_review_flag!
    sign_in channel_mod
    expect_hidden(article.path)
  end

  it "does not let a suspended channel moderator through" do
    channel_mod.add_role(:suspended)
    sign_in channel_mod
    expect_hidden(article.path)
  end

  it "keeps a super moderator out of someone else's plain draft" do
    draft = Article.create!(user: author, title: "Draf Biasa", body_markdown: "Isi.", published: false)
    sign_in super_mod
    expect_hidden(draft.path)
  end

  it "does not let a suspended author through" do
    author.add_role(:suspended)
    sign_in author
    expect_hidden(article.path)
  end

  it "shows the plain banner variant to the owner with a (pending) review and not the reviewer variant" do
    sign_in author
    get preview_path

    banner = Nokogiri::HTML(response.body).at_css(".opini-review__preview-banner")
    expect(banner["data-review-viewer"]).to eq("author")
    expect(banner.text).to include(I18n.t("opini.review.preview.menunggu_tinjauan",
                                          date: Time.current.strftime("%d/%m/%Y")))
  end

  it "hides the banner and the content from a stranger who only guesses at the path" do
    sign_in stranger
    expect_hidden(article.path)
  end

  describe "entry points" do
    it "returns a preview-bearing current_state_path from the editor save (articles#create / #update)" do
      sign_in author
      post "/articles", params: { article: { title: "Baru OD21", body_markdown: "Isi.", tag_list: channel,
                                             published: true } }.to_json,
                        headers: { "Content-Type" => "application/json", "Accept" => "application/json" }
      expect(response).to have_http_status(:ok)
      path = response.parsed_body["current_state_path"]
      expect(path).to include("?preview=")

      get path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("data-review-status=\"menunggu_tinjauan\"")

      put "/articles/#{response.parsed_body['id'] || Article.last.id}",
          params: { article: { title: "Baru OD21 ubah", body_markdown: "Isi lagi.", published: true } }.to_json,
          headers: { "Content-Type" => "application/json", "Accept" => "application/json" }
      expect(response.parsed_body["current_state_path"]).to include("?preview=")
    end

    it "links the dashboard row to a reachable preview" do
      article
      sign_in author
      get "/dashboard"
      href = Nokogiri::HTML(response.body).css("a").pluck("href").detect { |h| h.to_s.include?("preview=") }

      expect(href).to include(article.password)
      get href
      expect(response).to have_http_status(:ok)
    end

    it "links the author notifications (perlu revisi) to the editor, which the author can open" do
      allow(User).to receive(:staff_account).and_return(admin)
      Opini::Review::RequestRevision.call(admin, article, reason_codes: %w[lainnya], note: opini_valid_note)
      Opini::Review::Notifier.deliver(article.opini_review_events.order(:id).last)
      notification = Notification.where(user_id: author.id, action: "OpiniReview").last
      sign_in author
      get "/notifications"
      expect(response).to have_http_status(:ok)
      expect(notification).to be_present
      edit_path = notification.json_data.dig("article", "edit_path")
      expect(edit_path).to eq("#{article.path}/edit")

      get edit_path
      expect(response).to have_http_status(:ok)
    end

    it "lets reviewers open the review detail and the article page from the queue" do
      sign_in channel_mod
      get "/mod/tinjauan"
      expect(response).to have_http_status(:ok)
      get "/mod/tinjauan/#{article.id}"
      expect(response).to have_http_status(:ok)
      get article.path
      expect_preview_redirect
    end
  end
end
