require "rails_helper"

# Fork Opini Portal (F10): Topik Pilihan (Settings::Campaign) dan Kegiatan (Event).
RSpec.describe Opini::Programs do
  let(:flag_on) { true }

  before do
    Rails.cache.clear
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(described_class::FLAG).and_return(flag_on)
  end

  after { Settings::Campaign.clear_cache } # rollback transaksi tidak membersihkan cache Settings

  def configure_campaign(tags: %w[lingkungan], enabled: true, title: "Banjir Kota", weeks: 4)
    Settings::Campaign.featured_tags = tags
    Settings::Campaign.sidebar_enabled = enabled
    Settings::Campaign.display_name = title
    Settings::Campaign.articles_expiry_time = weeks
  end

  describe ".topic" do
    it "is the first featured tag as the main tag when flag, sidebar_enabled and a tag are present" do
      configure_campaign(tags: %w[lingkungan iklim])
      topic = described_class.topic
      expect(topic.tag).to eq("lingkungan")
      expect(topic.title).to eq("Banjir Kota")
      expect(topic.write_path).to eq("/new/lingkungan")
      expect(topic.tag_path).to eq("/t/lingkungan")
      expect(topic.weeks).to eq(4)
    end

    it "falls back to the tag name when the title is blank" do
      configure_campaign(title: "")
      expect(described_class.topic.title).to eq("lingkungan")
    end

    it "is nil when sidebar_enabled is off" do
      configure_campaign(enabled: false)
      expect(described_class.topic).to be_nil
    end

    it "is nil without a featured tag" do
      configure_campaign(tags: [])
      expect(described_class.topic).to be_nil
    end

    it "only accepts http(s) or site-relative URLs" do
      configure_campaign
      Settings::Campaign.url = "javascript:alert(1)"
      expect(described_class.topic.url).to be_nil
      Settings::Campaign.url = "//evil.example"
      expect(described_class.topic.url).to be_nil
      Settings::Campaign.url = "/\\evil.example"
      expect(described_class.topic.url).to be_nil
      Settings::Campaign.url = "/p/program-topik"
      expect(described_class.topic.url).to eq("/p/program-topik")
    end

    context "when the flag is off" do
      let(:flag_on) { false }

      it "is nil and the cache token is empty" do
        configure_campaign
        expect(described_class.topic).to be_nil
        expect(described_class.cache_token).to eq("")
      end
    end
  end

  describe ".cache_token" do
    it "changes when the campaign settings change" do
      configure_campaign
      before_token = described_class.cache_token
      expect(before_token).to start_with("p")
      Settings::Campaign.display_name = "Judul Baru"
      expect(described_class.cache_token).not_to eq(before_token)
    end
  end

  describe ".topic_article_ids" do
    before { configure_campaign(weeks: 2) }

    it "returns recent published articles with the main tag within the display period, newest first" do
      older = create(:article, :past, past_published_at: 5.days.ago, tags: "lingkungan", score: 5)
      newer = create(:article, :past, past_published_at: 1.day.ago, tags: "lingkungan", score: 5)
      create(:article, :past, past_published_at: 30.days.ago, tags: "lingkungan", score: 5) # lewat masa tayang
      create(:article, :past, past_published_at: 1.day.ago, tags: "ekonomi", score: 5) # tag lain
      status = create(:article, :past, past_published_at: 1.day.ago, tags: "lingkungan", score: 5)
      status.update_columns(type_of: Article.type_ofs.fetch("status")) # bukan tulisan penuh
      expect(described_class.topic_article_ids).to eq([newer.id, older.id])
    end

    it "is empty without an active topic" do
      Settings::Campaign.sidebar_enabled = false
      expect(described_class.topic_article_ids).to eq([])
    end
  end

  describe ".upcoming_events" do
    it "lists published events that have not ended, soonest first, at most 3" do
      later = create(:event, title: "Nanti", start_time: 5.days.from_now, end_time: 6.days.from_now)
      soon = create(:event, title: "Segera", start_time: 1.day.from_now, end_time: 2.days.from_now)
      running = create(:event, title: "Berjalan", start_time: 1.hour.ago, end_time: 1.hour.from_now)
      create(:event, title: "Lewat", start_time: 3.days.ago, end_time: 2.days.ago)
      create(:event, title: "Draf", published: false)
      create(:event, title: "Keempat", start_time: 20.days.from_now, end_time: 21.days.from_now)

      expect(described_class.upcoming_events.to_a).to eq([running, soon, later])
    end

    context "when the flag is off" do
      let(:flag_on) { false }

      it "is empty" do
        create(:event)
        expect(described_class.upcoming_events).to be_empty
      end
    end
  end

  describe ".set_topic! and .topic_off!" do
    it "creates the tag as an approved regular tag and fills Settings::Campaign idempotently" do
      2.times { described_class.set_topic!(tag_name: "#Lingkungan", title: "Banjir", call_to_action: "Ayo", weeks: 3) }
      tag = Tag.find_by!(name: "lingkungan")
      expect(tag.supported).to be(true)
      expect(Tag.where(name: "lingkungan").count).to eq(1)
      expect(Settings::Campaign.featured_tags).to eq(["lingkungan"])
      expect(Settings::Campaign.display_name).to eq("Banjir")
      expect(Settings::Campaign.call_to_action).to eq("Ayo")
      expect(Settings::Campaign.articles_expiry_time).to eq(3)
      expect(Settings::Campaign.sidebar_enabled).to be(true)
      expect(Opini::Channels.tag_ids).not_to include(tag.id)
    end

    it "keeps an existing tag untouched" do
      existing = create(:tag, name: "iklim", supported: false)
      described_class.set_topic!(tag_name: "iklim")
      expect(existing.reload.supported).to be(false)
    end

    it "clears the old title and call to action when the topic tag changes" do
      described_class.set_topic!(tag_name: "taga", title: "Judul A", call_to_action: "Ajakan A", weeks: 4)
      described_class.set_topic!(tag_name: "tagb")
      expect(described_class.topic.title).to eq("tagb")
      expect(described_class.topic.call_to_action).to eq("")
    end

    it "keeps unspecified fields when the same tag is set again" do
      described_class.set_topic!(tag_name: "taga", title: "Judul A", call_to_action: "Ajakan A")
      described_class.set_topic!(tag_name: "taga", weeks: 6)
      expect(described_class.topic.title).to eq("Judul A")
      expect(described_class.topic.call_to_action).to eq("Ajakan A")
      expect(described_class.topic.weeks).to eq(6)
    end

    it "turns an invalid tag name into ArgumentError" do
      expect { described_class.set_topic!(tag_name: "a b!") }.to raise_error(ArgumentError, /tag tidak valid/)
    end

    it "rejects a blank tag" do
      expect { described_class.set_topic!(tag_name: " ") }.to raise_error(ArgumentError)
    end

    it "turns the topic off" do
      configure_campaign
      described_class.topic_off!
      expect(Settings::Campaign.sidebar_enabled).to be(false)
      expect(described_class.topic).to be_nil
    end
  end
end
