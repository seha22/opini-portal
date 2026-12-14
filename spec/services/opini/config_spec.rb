require "rails_helper"

RSpec.describe Opini::Config do
  after { Settings::Opini.clear_cache }

  it "uses six official channels and 30 articles by default" do
    expect(Settings::Opini.primary_channels).to eq(%w[opini nasional ekonomi teknologi humaniora budaya])
    expect(Settings::Opini.ranking_widgets_min_articles).to eq(30)
  end

  it "changes the cache token when either setting changes" do
    original = described_class.cache_token
    described_class.set("primary_channels", "hiburan opini nasional ekonomi teknologi budaya")
    after_channels = described_class.cache_token
    expect(after_channels).not_to eq(original)
    described_class.set("ranking_widgets_min_articles", "0")
    expect(described_class.cache_token).not_to eq(after_channels)
  end

  it "rejects duplicate channels and malformed thresholds" do
    expect do
      described_class.set("primary_channels", "opini opini nasional ekonomi teknologi budaya")
    end.to raise_error(ArgumentError, /kanal resmi/)
    %w[-1 30abc 1.5].each do |value|
      expect do
        described_class.set("ranking_widgets_min_articles", value)
      end.to raise_error(ArgumentError, /bilangan bulat/)
    end
  end

  describe "tag list settings (OD-19)" do
    it "defaults to empty lists" do
      expect(Settings::Opini.story_tags).to eq([])
      expect(Settings::Opini.liputan_tags).to eq([])
      expect(Settings::Opini.topic_tags).to eq([])
    end

    it "normalizes case, hash prefix, separators and duplicates, and changes the cache token" do
      token = described_class.cache_token
      described_class.set("story_tags", "#Pemilu, banjir\nPEMILU  gizi")
      expect(Settings::Opini.story_tags).to eq(%w[pemilu banjir gizi])
      expect(described_class.cache_token).not_to eq(token)
    end

    it "accepts the maximum and rejects one more" do
      described_class.set("story_tags", (1..12).map { |i| "t#{i}" }.join(" "))
      described_class.set("liputan_tags", "a b c")
      described_class.set("topic_tags", (1..12).map { |i| "t#{i}" }.join(","))
      expect { described_class.set("story_tags", (1..13).map { |i| "t#{i}" }.join(" ")) }
        .to raise_error(ArgumentError, /maksimal 12/)
      expect { described_class.set("liputan_tags", "a b c d") }.to raise_error(ArgumentError, /maksimal 3/)
    end

    it "rejects malformed slugs without saving" do
      ["bad_slug", "a-b", "<b>x</b>", "x" * 31].each do |value|
        expect { described_class.set("topic_tags", value) }.to raise_error(ArgumentError, /tidak valid/)
      end
      expect(Settings::Opini.topic_tags).to eq([])
    end

    it "can be cleared with an empty value" do
      described_class.set("story_tags", "abc")
      expect(described_class.set("story_tags", "")).to be(true)
      expect(Settings::Opini.story_tags).to eq([])
    end
  end

  it "retries an edge purge without updating an unchanged setting" do
    allow(Rails.env).to receive(:local?).and_return(false)
    allow(EdgeCache::PurgeByKey).to receive(:call)

    expect(described_class.set("ranking_widgets_min_articles", "42")).to be(true)
    expect do
      expect(described_class.set("ranking_widgets_min_articles", "42")).to be(false)
    end.not_to change { Settings::Opini.find_by!(var: "ranking_widgets_min_articles").updated_at }
    expect(EdgeCache::PurgeByKey).to have_received(:call)
      .with(include("opini-channel-bar"), fallback_paths: include("/", "/t/opini")).twice
  end

  describe "video_urls (OD-19 Fase 2)" do
    let(:url) { "https://youtu.be/dQw4w9WgXcQ | Judul, satu" }

    it "stores the canonical form and keeps commas in titles" do
      expect(described_class.set("video_urls", "#{url}\nhttps://www.youtube.com/shorts/abcdefghijk")).to be(true)
      expect(Settings::Opini.video_urls).to eq(
        ["https://www.youtube.com/watch?v=dQw4w9WgXcQ | Judul, satu", "https://www.youtube.com/shorts/abcdefghijk"],
      )
    end

    it "rejects invalid input without saving, and can be cleared" do
      expect { described_class.set("video_urls", "https://evil.com/x") }.to raise_error(ArgumentError, /video_urls/)
      expect(Settings::Opini.video_urls).to eq([])
      described_class.set("video_urls", url)
      expect(described_class.set("video_urls", "")).to be(true)
      expect(Settings::Opini.video_urls).to eq([])
    end
  end
end
