require "rails_helper"

# Fork Opini Portal (F10): banner Topik Pilihan, widget Kegiatan di beranda, ajakan di editor.
RSpec.describe "Opini programs" do
  let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }
  let(:stubbed_flags) { {} }

  def flag(name, enabled)
    stubbed_flags[name] = enabled
    allow(FeatureFlag).to receive(:enabled?).and_wrap_original do |original, flag_name, *args|
      stubbed_flags.fetch(flag_name) { original.call(flag_name, *args) }
    end
  end

  def doc
    Nokogiri::HTML(response.body)
  end

  after { Settings::Campaign.clear_cache } # rollback transaksi tidak membersihkan cache Settings

  def configure_topic
    Settings::Campaign.featured_tags = %w[lingkungan]
    Settings::Campaign.sidebar_enabled = true
    Settings::Campaign.display_name = "Banjir Kota"
    Settings::Campaign.call_to_action = "Ceritakan banjir di lingkunganmu"
    Settings::Campaign.articles_expiry_time = 4
  end

  before do
    allow(Settings::UserExperience).to receive(:default_locale).and_return("id")
    Rails.cache.clear
    slugs.each { |slug| create(:tag, name: slug, supported: true) }
    flag(:opini_home, true)
  end

  context "when the opini_programs flag is on" do
    before { flag(Opini::Programs::FLAG, true) }

    it "shows the topic banner with a title, a link to read more, and the latest posts" do
      configure_topic
      create(:article, :past, past_published_at: 1.day.ago, tags: "lingkungan", score: 5,
                              title: "Air Naik di Gang Kami")
      get "/"
      banner = doc.at_css("[data-opini-topic]")
      expect(banner).to be_present
      expect(banner.text).to include("Topik Pilihan", "Banjir Kota", "Air Naik di Gang Kami")
      hrefs = banner.css("a").pluck("href")
      expect(hrefs).to include("/t/lingkungan")
      expect(hrefs).not_to include("/new/lingkungan")
      expect(banner.text).not_to include("Ceritakan banjir di lingkunganmu")
    end

    it "escapes the title" do
      configure_topic
      Settings::Campaign.display_name = "<script>alert(1)</script>"
      get "/"
      expect(response.body).not_to include("<script>alert(1)</script>")
    end

    it "refreshes when the campaign changes" do
      configure_topic
      get "/"
      Settings::Campaign.display_name = "Judul Berganti"
      get "/"
      expect(doc.at_css("[data-opini-topic]").text).to include("Judul Berganti")
    end

    it "shows no banner when no topic is active" do
      configure_topic
      Settings::Campaign.sidebar_enabled = false
      get "/"
      expect(doc.at_css("[data-opini-topic]")).to be_nil
    end

    it "shows the Kegiatan widget with upcoming events only and hides it when empty" do
      get "/"
      expect(response.body).not_to include("opini-events-title")

      create(:event, title: "Lomba Esai Warga", start_time: 1.day.from_now, end_time: 2.days.from_now,
                     type_of: "challenge")
      create(:event, title: "Acara Lewat", start_time: 3.days.ago, end_time: 2.days.ago)
      create(:event, title: "Acara Draf", published: false)
      Rails.cache.clear
      get "/"
      widget = doc.at_css("#opini-events-title")&.parent
      expect(doc.at_css(".opini-home__body--with-sidebar")).to be_present
      expect(doc.css(".opini-sidebar h2").pluck("id")).to eq(["opini-events-title"])
      expect(widget.text).to include("Kegiatan", "Lomba Esai Warga", "Tantangan")
      expect(widget.text).not_to include("Acara Lewat", "Acara Draf")
      expect(widget.css("a").pluck("href")).to include(a_string_starting_with("/events/"))
    end

    it "shows the editor hint on /new when a topic is active" do
      configure_topic
      user = create(:user)
      sign_in user
      get "/new"
      expect(doc.at_css("[data-opini-topic-hint]").text)
        .to include("Topik Pilihan pekan ini: Banjir Kota", "#lingkungan")
    end

    it "prefills the topic tag via /new/<tag>" do
      configure_topic
      create(:tag, name: "lingkungan", supported: true) unless Tag.exists?(name: "lingkungan")
      sign_in create(:user)
      get "/new/lingkungan"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("lingkungan")
    end

    it "keeps the stock event pages working in Indonesian" do
      event = create(:event, title: "Lomba Esai Warga")
      get "/events"
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("translation missing")
      get event.path
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("translation missing")
    end
  end

  context "when the opini_programs flag is off" do
    before { flag(Opini::Programs::FLAG, false) }

    it "shows neither banner nor events widget on the home page" do
      configure_topic
      create(:event, title: "Lomba Esai Warga")
      get "/"
      expect(response).to have_http_status(:ok)
      expect(doc.at_css("[data-opini-topic]")).to be_nil
      expect(response.body).not_to include("opini-events-title")
    end

    it "shows no editor hint" do
      configure_topic
      sign_in create(:user)
      get "/new"
      expect(doc.at_css("[data-opini-topic-hint]")).to be_nil
    end
  end
end
