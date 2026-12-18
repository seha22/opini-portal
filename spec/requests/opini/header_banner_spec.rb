require "rails_helper"

RSpec.describe "Opini header banner (OD-20)" do
  def enable_opini_home(enabled: true)
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(enabled)
  end

  def banner(attrs = {})
    create(:billboard, { placement_area: "header_banner", approved: true, published: true,
                         body_markdown: "<p>Promo <a href=\"https://example.com/x\">klik</a></p>",
                         type_of: :in_house }.merge(attrs))
  end

  before do
    Rails.cache.clear
    enable_opini_home
  end

  describe "GET /header-banner" do
    it "renders nothing when there is no live header banner" do
      get "/header-banner"
      expect(response).to have_http_status(:ok)
      expect(response.body.strip).to be_empty
    end

    it "renders a single banner without controls" do
      live = banner
      get "/header-banner"
      doc = Nokogiri::HTML(response.body)

      expect(doc.css(".opini-hb__slide").size).to eq(1)
      expect(doc.at_css(".opini-hb__nav")).to be_nil
      expect(doc.at_css(".opini-hb__dots")).to be_nil
      expect(doc.at_css(".opini-hb__toggle")).to be_nil
      expect(doc.at_css("[aria-roledescription='carousel']")).to be_nil
      unit = doc.at_css("[data-display-unit]")
      expect(unit["data-id"]).to eq(live.id.to_s)
    end

    it "keeps the billboard tracking attributes on every slide" do
      live = banner
      get "/header-banner"
      unit = Nokogiri::HTML(response.body).at_css("[data-display-unit]")

      expect(unit["data-id"]).to eq(live.id.to_s)
      expect(unit["data-placement-area"]).to eq("header_banner")
      expect(unit["data-category-click"]).to eq(BillboardEvent::CATEGORY_CLICK)
      expect(unit["data-category-impression"]).to eq(BillboardEvent::CATEGORY_IMPRESSION)
      expect(unit["data-context-type"]).to eq(BillboardEvent::CONTEXT_TYPE_HOME)
      expect(unit["class"]).to include("js-billboard")
    end

    it "renders an accessible carousel for two or more banners", :aggregate_failures do
      first = banner(priority: true)
      second = banner
      third = banner
      get "/header-banner"
      doc = Nokogiri::HTML(response.body)

      root = doc.at_css("[data-opini-header-banner-root]")
      expect(root["role"]).to eq("region")
      expect(root["aria-roledescription"]).to eq("carousel")
      expect(root["aria-label"]).to eq(I18n.t("views.opini.header_banner.region_label"))
      expect(root["data-interval"]).to eq("5000")

      slides = doc.css(".opini-hb__slide")
      expect(slides.size).to eq(3)
      expect(slides.pluck("aria-roledescription").uniq).to eq(["slide"])
      expect(slides.first["aria-label"]).to eq(I18n.t("views.opini.header_banner.slide_label", current: 1, total: 3))
      expect(slides.map { |s| s.at_css("[data-display-unit]")["data-id"].to_i })
        .to eq([first.id, third.id, second.id])

      # Hanya slide pertama yang terlihat; slide tersembunyi tidak mengukur impresi.
      expect(slides.first["hidden"]).to be_nil
      expect(slides[1..].map { |s| s.key?("hidden") }).to all(be(true))

      expect(doc.at_css("[data-opini-hb-prev]")["aria-label"]).to eq(I18n.t("views.opini.header_banner.previous"))
      expect(doc.at_css("[data-opini-hb-next]")["aria-label"]).to eq(I18n.t("views.opini.header_banner.next"))
      dots = doc.css("[data-opini-hb-dot]")
      expect(dots.size).to eq(3)
      expect(dots.first["aria-label"]).to eq(I18n.t("views.opini.header_banner.go_to_slide", number: 1))
      expect(dots.first["aria-current"]).to eq("true")
      expect(doc.at_css("[data-opini-hb-toggle]")["aria-label"]).to eq(I18n.t("views.opini.header_banner.pause"))
    end

    it "marks external billboards as promoted and escapes the custom label" do
      banner(type_of: :external, custom_display_label: "<script>alert(1)</script>")
      get "/header-banner"

      expect(response.body).not_to include("<script>alert(1)</script>")
      expect(response.body).to include(I18n.t("billboard.promoted"))
    end

    it "serves signed-out visitors from the shared edge cache with surrogate keys" do
      live = banner
      get "/header-banner"

      expect(response.headers["Surrogate-Control"]).to include("max-age=")
      keys = response.headers["Surrogate-Key"].split
      expect(keys).to include(live.record_key, BillboardPlacementAreaConfig::RESPONSES_SURROGATE_KEY)
    end

    it "filters by display_to for signed-out visitors" do
      logged_in = banner(display_to: :logged_in)
      out = banner(display_to: :logged_out)
      get "/header-banner"

      ids = Nokogiri::HTML(response.body).css("[data-display-unit]").map { |u| u["data-id"].to_i }
      expect(ids).to eq([out.id])
      expect(ids).not_to include(logged_in.id)
    end

    context "when signed in" do
      let(:user) { create(:user) }

      before { sign_in user }

      it "returns only logged_in and all banners and never shares the response" do
        inn = banner(display_to: :logged_in)
        out = banner(display_to: :logged_out)
        all = banner(display_to: :all)
        get "/header-banner"

        ids = Nokogiri::HTML(response.body).css("[data-display-unit]").map { |u| u["data-id"].to_i }
        expect(ids).to contain_exactly(inn.id, all.id)
        expect(ids).not_to include(out.id)
        expect(response.headers["Surrogate-Control"]).to be_blank
        expect(response.headers["Cache-Control"].to_s).not_to include("public")
      end
    end

    it "renders nothing when billboards are disabled by ENV" do
      banner
      allow(ApplicationConfig).to receive(:[]).and_call_original
      allow(ApplicationConfig).to receive(:[]).with("DISABLE_BILLBOARDS").and_return("yes")
      get "/header-banner"
      expect(response.body.strip).to be_empty
    end
  end

  describe "layout placeholder" do
    def placeholder(doc)
      doc.at_css("[data-opini-header-banner]")
    end

    it "emits no output at all without a live header banner" do
      get root_path
      expect(response.body).not_to include("data-opini-header-banner")
      expect(response.body).not_to include("opiniHeaderBanner")
    end

    it "emits an async placeholder right below the channel bar and broadcast slot" do
      banner
      get root_path
      doc = Nokogiri::HTML(response.body)

      node = placeholder(doc)
      expect(node).to be_present
      expect(node["data-async-url"]).to eq("/header-banner")
      expect(node["class"]).to include("js-bb-c")
      expect(node.inner_html.strip).to be_empty

      html = response.body
      expect(html.index('id="opini-channel-bar"')).to be < html.index('id="active-broadcast"')
      expect(html.index('id="active-broadcast"')).to be < html.index("data-opini-header-banner")
      expect(html.index("data-opini-header-banner")).to be < html.index('id="page-content"')
    end

    it "is identical for anonymous and signed-in visitors (the list itself is fetched async)" do
      banner(display_to: :logged_in)
      get root_path
      expect(placeholder(Nokogiri::HTML(response.body))).to be_present
    end

    it "loads the billboard and header banner packs" do
      banner
      get root_path
      expect(response.body).to include("opiniHeaderBanner")
      expect(response.body).to match(/billboard[-\w]*\.js/)
    end

    it "appears on other public pages" do
      banner
      create(:article, published: true)
      get "/topik"
      expect(placeholder(Nokogiri::HTML(response.body))).to be_present
    end

    it "is skipped for embedded views" do
      banner
      get root_path(mode: "embed")
      expect(response.body).not_to include("data-opini-header-banner")
    end

    it "is skipped when the opini_home flag is off" do
      enable_opini_home(enabled: false)
      banner
      get root_path
      expect(response.body).not_to include("data-opini-header-banner")
    end

    it "is not part of the admin layout" do
      banner
      sign_in create(:user, :super_admin)
      get admin_path
      expect(response.body).not_to include("data-opini-header-banner")
    end
  end
end
