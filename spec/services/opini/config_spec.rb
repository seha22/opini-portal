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
end
