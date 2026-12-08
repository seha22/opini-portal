require "rails_helper"

# Fork Opini Portal (F8): aksi kurasi staf, panel moderasi, dan halaman /mod/kurasi.
# Locale request spec = en; teks id diperiksa lewat spec i18n dan spec view lain.
RSpec.describe "Opini curation actions" do
  let(:article) { create(:article) }
  let(:staff) { create(:user, :super_moderator) }

  # ApplicationController#not_found melempar RecordNotFound (pola request spec Forem).
  def expect_not_found(verb, path, **options)
    expect { public_send(verb, path, **options) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  before { Rails.cache.clear }

  after { FeatureFlag.remove(Opini::Curation::FLAG) if FeatureFlag.exist?(Opini::Curation::FLAG) }

  context "when the flag is off" do
    it "returns 404 for the staff page and for actions, and renders no panel or link" do
      sign_in staff
      expect_not_found(:get, opini_curations_path)
      expect_not_found(:post, opini_curation_path(article.id, "utama"))
      get "#{article.path}/actions_panel"
      expect(response.body).not_to include("opini-curation-panel")
      get "/mod"
      expect(response.body).not_to include(opini_curations_path)
      expect(Opini::ArticleCuration.count).to eq(0)
    end
  end

  context "when the flag is on" do
    before { FeatureFlag.enable(Opini::Curation::FLAG) }

    it "lets staff headline and revoke an article, redirecting to the panel with a flash" do
      sign_in staff
      post opini_curation_path(article.id, "utama")
      expect(response).to redirect_to("#{article.path}/actions_panel")
      expect(article.reload.featured).to be(true)
      expect(Opini::ArticleCuration.find_by(article_id: article.id).headline_by).to eq(staff)

      follow_redirect!
      expect(response.body).to include(I18n.t("opini.curation.flash.headlined"))

      delete opini_curation_path(article.id, "utama")
      expect(Opini::ArticleCuration.find_by(article_id: article.id).headline_at).to be_nil

      delete opini_curation_path(article.id, "pilihan")
      expect(article.reload.featured).to be(false)
    end

    it "resurfaces an old article and goes back to the index when asked" do
      article.update_columns(published_at: 40.days.ago)
      sign_in staff
      post opini_curation_path(article.id, "diangkat"), params: { back: "index" }
      expect(response).to redirect_to(opini_curations_path)
      expect(Opini::ArticleCuration.active_resurfaced.pluck(:article_id)).to eq([article.id])
    end

    it "shows a flash error and changes nothing for a recent article" do
      sign_in staff
      post opini_curation_path(article.id, "diangkat")
      expect(Opini::ArticleCuration.count).to eq(0)
      follow_redirect!
      expect(response.body).to include(I18n.t("opini.curation.errors.too_recent", days: 30))
    end

    it "does not follow an arbitrary back parameter" do
      sign_in staff
      post opini_curation_path(article.id, "pilihan"), params: { back: "https://evil.example" }
      expect(response).to redirect_to("#{article.path}/actions_panel")
    end

    it "rejects channel moderators, trusted users and authors" do
      tag = create(:tag, name: "opini", supported: true)
      moderator = create(:user, :trusted).tap { |user| user.add_role(:tag_moderator, tag) }
      [moderator, create(:user, :trusted), article.user].each do |user|
        sign_in user
        expect_not_found(:post, opini_curation_path(article.id, "pilihan"))
        expect_not_found(:get, opini_curations_path)
      end
      expect(article.reload.featured).to be(false)
      expect(Opini::ArticleCuration.count).to eq(0)
    end

    it "does not act for signed-out visitors" do
      post opini_curation_path(article.id, "pilihan")
      expect(response).not_to have_http_status(:ok)
      expect(article.reload.featured).to be(false)
    end

    it "enforces CSRF" do
      sign_in staff
      original = ActionController::Base.allow_forgery_protection
      ActionController::Base.allow_forgery_protection = true
      begin
        post opini_curation_path(article.id, "pilihan")
      rescue ActionController::InvalidAuthenticityToken
        nil
      ensure
        ActionController::Base.allow_forgery_protection = original
      end
      expect(article.reload.featured).to be(false)
    end

    it "returns 404 for an unknown article" do
      sign_in staff
      expect_not_found(:post, opini_curation_path(0, "pilihan"))
    end

    describe "moderator panel" do
      it "shows the curation panel with buttons to staff" do
        sign_in staff
        get "#{article.path}/actions_panel"
        expect(Nokogiri::HTML(response.body).at_css(".opini-curation-panel")).to be_present
        expect(response.body).to include(I18n.t("opini.curation.panel.headline"))
        expect(response.body).to include(I18n.t("opini.curation.panel.feature"))
        expect(response.body).to include(I18n.t("opini.curation.panel.resurface_hint", days: 30))
      end

      it "offers revoke buttons and resurfacing for an old headline" do
        article.update_columns(published_at: 40.days.ago)
        Opini::Curation.headline!(staff, article.reload)
        sign_in staff
        get "#{article.path}/actions_panel"
        expect(response.body).to include(I18n.t("opini.curation.panel.unheadline"))
        expect(response.body).to include(I18n.t("opini.curation.panel.resurface"))
      end

      it "is hidden from a channel moderator" do
        tag = create(:tag, name: "opini", supported: true)
        moderator = create(:user, :trusted).tap { |user| user.add_role(:tag_moderator, tag) }
        article.update!(tag_list: "opini")
        sign_in moderator
        get "#{article.path}/actions_panel"
        expect(response.body).not_to include("opini-curation-panel")
      end
    end

    describe "GET /mod/kurasi" do
      it "lists active headlines and resurfaced posts with revoke buttons, and is linked from /mod" do
        old = create(:article).tap { |item| item.update_columns(published_at: 40.days.ago) }
        Opini::Curation.headline!(staff, article)
        Opini::Curation.resurface!(staff, old)
        sign_in staff
        get opini_curations_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(CGI.escapeHTML(article.title), CGI.escapeHTML(old.title))
        expect(response.body).to include(I18n.t("opini.curation.index.revoke_headline"))
        expect(response.headers["Cache-Control"]).to include("no-store")

        get "/mod"
        expect(response.body).to include(opini_curations_path)
      end
    end
  end
end
