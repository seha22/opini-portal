require "rails_helper"

# Fork Opini Portal (F9): label reaksi Indonesia di halaman artikel/notifikasi/kartu + widget Nilai Tertinggi.
RSpec.describe "Opini meaningful reactions" do
  let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }

  def doc
    Nokogiri::HTML(response.body)
  end

  def set_reactions_flag(enabled)
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(Opini::Reactions::FLAG).and_return(enabled)
    allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(true)
  end

  before do
    allow(Settings::UserExperience).to receive(:default_locale).and_return("id")
    Rails.cache.clear
    slugs.each { |slug| create(:tag, name: slug, supported: true) }
  end

  describe "article page" do
    let(:article) { create(:article, score: 10) }

    it "shows the stock Forem labels when the flag is off" do
      set_reactions_flag(false)
      get article.path
      expect(doc.css("#reaction-butt-like").first["aria-label"]).to eq("Like")
      expect(doc.css("#reaction-category-resources img").pluck("data-name")).to include("Unicorn", "Fire")
      expect(response.body).not_to include("Bermanfaat")
    end

    it "shows Indonesian labels on the buttons and the category resources when the flag is on" do
      set_reactions_flag(true)
      get article.path
      expect(doc.css("#reaction-butt-like").first["aria-label"]).to eq("Bermanfaat")
      expect(doc.css("#reaction-butt-fire").first["aria-label"]).to eq("Tajam")
      expect(doc.css("#reaction-category-resources img").pluck("data-name"))
        .to eq(%w[Bermanfaat Inspiratif Mencerahkan Setuju Tajam])
      expect(doc.css("#reaction-category-resources img").pluck("data-slug")).to eq(%w[like unicorn exploding_head
                                                                                      raised_hands fire])
      expect(doc.at_css("#reaction-drawer-trigger .crayons-tooltip__content").text.strip).to eq("Beri nilai")
    end
  end

  describe "reaction notification" do
    let(:author) { create(:user) }
    let(:reactor) { create(:user) }
    let(:article) { create(:article, user: author) }

    # Partial agregat memakai data-tooltip, partial tunggal memakai title pada gambar.
    def notification_labels
      doc.css("[data-tooltip], img.reaction-image").filter_map { |node| node["data-tooltip"] || node["title"] }
    end

    before do
      reaction = create(:reaction, reactable: article, user: reactor, category: "unicorn")
      Notification.send_reaction_notification_without_delay(reaction, author)
      sign_in author
    end

    it "uses the Indonesian label as the icon title when the flag is on" do
      set_reactions_flag(true)
      get "/notifications"
      expect(notification_labels).to include("Inspiratif")
    end

    it "keeps the stock title when the flag is off" do
      set_reactions_flag(false)
      get "/notifications"
      expect(notification_labels).to include("Unicorn")
      expect(notification_labels).not_to include("Inspiratif")
    end
  end

  describe "home page" do
    let!(:rated) { create(:article, score: 10, title: "Tulisan Banyak Nilai") }

    before do
      reaction = create(:reaction, reactable: rated, category: "like", user: create(:user))
      reaction.update_columns(created_at: 1.hour.ago)
    end

    it "shows the Nilai Tertinggi widget and 'nilai' vocabulary when the flag is on" do
      set_reactions_flag(true)
      get "/"
      widget = doc.at_css("section[aria-labelledby='opini-top-rated-title']")
      expect(widget).to be_present
      expect(widget.text).to include("Nilai Tertinggi", "Tulisan Banyak Nilai")
      expect(response.body).to match(/\d+ nilai/)
    end

    it "does not render the widget when the flag is on but nothing was rated" do
      set_reactions_flag(true)
      Reaction.delete_all
      get "/"
      expect(doc.at_css("#opini-top-rated-title")).to be_nil
    end

    it "does not render the widget and keeps 'reaksi' when the flag is off" do
      set_reactions_flag(false)
      get "/"
      expect(doc.at_css("#opini-top-rated-title")).to be_nil
      expect(response.body).not_to match(/\d+ nilai/)
    end
  end
end
