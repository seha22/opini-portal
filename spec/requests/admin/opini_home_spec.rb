require "rails_helper"

# Fork Opini Portal (OD-19): halaman admin pengaturan beranda opini.
RSpec.describe "/admin/customization/opini_home" do
  let(:admin) { create(:user, :super_admin) }
  let(:channels) { "opini, nasional, ekonomi, teknologi, humaniora, budaya" }

  after { Settings::Opini.clear_cache }

  context "when user is not an admin", :proper_status do
    it "responds with 404 on show and update, without saving" do
      sign_in create(:user)
      get admin_opini_home_path
      expect(response).to have_http_status(:not_found)
      patch admin_opini_home_path, params: { opini_home: { story_tags: "abc" } }
      expect(response).to have_http_status(:not_found)
      expect(Settings::Opini.story_tags).to eq([])
    end
  end

  context "when user is an admin" do
    before { sign_in admin }

    it "shows every setting with its current value" do
      Opini::Config.set("story_tags", "alfa beta")
      get admin_opini_home_path
      expect(response).to have_http_status(:ok)
      doc = Nokogiri::HTML(response.body)
      expect(doc.css("textarea, input[type=text]").pluck("name")).to include(
        "opini_home[primary_channels]", "opini_home[ranking_widgets_min_articles]", "opini_home[story_tags]",
        "opini_home[liputan_tags]", "opini_home[topic_tags]"
      )
      expect(doc.at_css("textarea[name='opini_home[story_tags]']").text.split).to eq(%w[alfa beta])
    end

    it "lists the menu entry" do
      get admin_opini_home_path
      expect(response.body).to include("Beranda Opini")
    end

    it "saves valid values, flashes success and changes the cache token" do
      token = Opini::Config.cache_token
      patch admin_opini_home_path, params: { opini_home: {
        primary_channels: channels, ranking_widgets_min_articles: "5",
        story_tags: "Pemilu\nbanjir", liputan_tags: "pilkada", topic_tags: "#gizi"
      } }
      expect(response).to redirect_to(admin_opini_home_path)
      expect(flash[:success]).to be_present
      expect(Settings::Opini.story_tags).to eq(%w[pemilu banjir])
      expect(Settings::Opini.liputan_tags).to eq(%w[pilkada])
      expect(Settings::Opini.topic_tags).to eq(%w[gizi])
      expect(Settings::Opini.ranking_widgets_min_articles).to eq(5)
      expect(Opini::Config.cache_token).not_to eq(token)
    end

    it "rejects invalid input, saves nothing and shows the errors" do
      patch admin_opini_home_path, params: { opini_home: {
        primary_channels: channels, ranking_widgets_min_articles: "5",
        story_tags: "Tag_Valid\n<b>x</b>", liputan_tags: "a b c d", topic_tags: ""
      } }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("tidak valid").and include("maksimal 3")
      expect(Settings::Opini.ranking_widgets_min_articles).to eq(30)
      expect(Settings::Opini.story_tags).to eq([])
    end

    it "warns (not errors) about slugs that are not tags yet" do
      create(:tag, name: "ada")
      patch admin_opini_home_path, params: { opini_home: {
        primary_channels: channels, ranking_widgets_min_articles: "30",
        story_tags: "ada\ntidakada", liputan_tags: "", topic_tags: ""
      } }
      expect(response).to redirect_to(admin_opini_home_path)
      get admin_opini_home_path
      doc = Nokogiri::HTML(response.body)
      expect(doc.at_css(".crayons-notice--warning strong").text).to eq("tidakada")
    end

    it "shows, saves and validates the video textarea" do
      get admin_opini_home_path
      doc = Nokogiri::HTML(response.body)
      expect(doc.at_css("textarea[name='opini_home[video_urls]']")).to be_present
      valid = { primary_channels: channels, ranking_widgets_min_articles: "30", story_tags: "", liputan_tags: "",
                topic_tags: "" }
      patch admin_opini_home_path, params: { opini_home: valid.merge(
        video_urls: "https://youtu.be/dQw4w9WgXcQ | Satu\nhttps://www.youtube.com/shorts/abcdefghijk",
      ) }
      expect(response).to redirect_to(admin_opini_home_path)
      expect(Settings::Opini.video_urls.size).to eq(2)
      get admin_opini_home_path
      expect(Nokogiri::HTML(response.body).at_css("textarea[name='opini_home[video_urls]']").text)
        .to include("https://www.youtube.com/watch?v=dQw4w9WgXcQ | Satu")

      patch admin_opini_home_path, params: { opini_home: valid.merge(video_urls: "https://evil.com/x") }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("video_urls")
      expect(Settings::Opini.video_urls.size).to eq(2)
    end
  end
end
