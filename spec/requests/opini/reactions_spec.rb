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
      expect(doc.css("#reaction-butt-fire").first["aria-label"]).to eq("Aktual")
      expect(doc.css("#reaction-category-resources img").pluck("data-name"))
        .to eq(%w[Aktual Inspiratif Bermanfaat Menarik Unik])
      expect(doc.css("#reaction-category-resources img").pluck("data-slug")).to eq(%w[fire unicorn like
                                                                                      raised_hands exploding_head])
      expect(doc.css(".reaction-drawer button[data-category]").pluck("data-category"))
        .to eq(%w[fire unicorn like raised_hands exploding_head])
      expect(doc.at_css("#reaction-drawer-trigger .crayons-tooltip__content").text.strip).to eq("Beri nilai")
    end

    it "uses a non-heart icon for the main button and the Bermanfaat category when the flag is on" do
      set_reactions_flag(true)
      get article.path
      trigger = doc.at_css("#reaction-drawer-trigger")
      expect(trigger.to_html).not_to match(/heart/i)
      expect(trigger.at_css("svg")).to be_present
      like_srcs = doc.css("#reaction-butt-like img").pluck("src")
      expect(like_srcs).not_to be_empty
      expect(like_srcs.join).not_to include("heart")
    end

    it "keeps the heart icon on the main button when the flag is off" do
      set_reactions_flag(false)
      get article.path
      expect(doc.at_css("#reaction-drawer-trigger").to_html).to match(/heart/i)
    end

    it "renders the per-category breakdown buttons in the new order with new labels" do
      set_reactions_flag(true)
      create(:reaction, reactable: article, category: "like", user: create(:user))
      article.update_columns(public_reactions_count: 1)
      get article.path
      expect(doc.css(".multiple_reactions_engagement button").pluck("aria-label"))
        .to eq(%w[Aktual Inspiratif Bermanfaat Menarik Unik])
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

    it "says 'memberi nilai' with a visible label when the flag is on" do
      set_reactions_flag(true)
      get "/notifications"
      text = doc.css(".notification").text.squish
      expect(text).to include("memberi nilai")
      expect(text).to include("Inspiratif")
      expect(text).not_to include("bereaksi")
    end

    it "renders the aggregated notification with labels and escapes the article title" do
      set_reactions_flag(true)
      article.update_columns(title: "<script>alert(1)</script> Judul")
      Reaction.delete_all
      Notification.delete_all
      [%w[unicorn], %w[fire]].each do |(category)|
        reaction = create(:reaction, reactable: article, user: create(:user), category: category)
        Notification.send_reaction_notification_without_delay(reaction, author)
      end
      get "/notifications"
      expect(response.body).not_to include("<script>alert(1)</script>")
      text = doc.css(".notification").text.squish
      expect(text).to include("memberi nilai", "Inspiratif", "Aktual")
      expect(doc.css(".notification strong").map(&:text)).to include("Inspiratif", "Aktual")
    end

    it "keeps 'bereaksi' when the flag is off" do
      set_reactions_flag(false)
      get "/notifications"
      expect(doc.css(".notification").text).to include("bereaksi")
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
      allow(Settings::Opini).to receive(:ranking_widgets_min_articles).and_return(1)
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
