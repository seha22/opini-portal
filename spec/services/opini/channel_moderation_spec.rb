require "rails_helper"

RSpec.describe Opini::ChannelModeration do
  let(:channel) { Opini::Setup::CHANNELS.first[:slug] }
  let(:other_channel) { Opini::Setup::CHANNELS.last[:slug] }
  let(:article) { create(:article, tags: "#{channel}, topik") }

  before do
    Opini::Setup::CHANNELS.each { |c| create(:tag, name: c[:slug], supported: true) }
    FeatureFlag.enable(described_class::FLAG)
  end

  after { FeatureFlag.remove(described_class::FLAG) if FeatureFlag.exist?(described_class::FLAG) }

  def tag_moderator_for(name, trusted: true)
    user = create(:user)
    user.add_role(:trusted) if trusted
    user.add_role(:tag_moderator, Tag.find_by(name: name))
    user
  end

  it "uses the :opini_channel_mod flag" do
    expect(described_class::FLAG).to eq(:opini_channel_mod)
  end

  describe ".allowed?" do
    it "permits a tag moderator of one of the article's official channels" do
      expect(described_class.allowed?(tag_moderator_for(channel), article)).to be(true)
    end

    it "permits when only one of several official channels matches" do
      multi = create(:article, tags: "#{channel}, #{other_channel}")
      expect(described_class.allowed?(tag_moderator_for(other_channel), multi)).to be(true)
    end

    it "forbids a moderator of another channel" do
      expect(described_class.allowed?(tag_moderator_for(other_channel), article)).to be(false)
    end

    it "forbids a plain trusted user" do
      expect(described_class.allowed?(create(:user, :trusted), article)).to be(false)
    end

    it "forbids a moderator of a non-official tag" do
      create(:tag, name: "topik")
      expect(described_class.allowed?(tag_moderator_for("topik"), article)).to be(false)
    end

    it "forbids when the article has no official channel" do
      plain = create(:article, tags: "topik")
      expect(described_class.allowed?(tag_moderator_for(channel), plain)).to be(false)
    end

    it "forbids when the flag is off" do
      FeatureFlag.disable(described_class::FLAG)
      expect(described_class.allowed?(tag_moderator_for(channel), article)).to be(false)
    end

    it "forbids suspended moderators" do
      user = tag_moderator_for(channel)
      user.add_role(:suspended)
      expect(described_class.allowed?(user, article)).to be(false)
    end

    it "forbids nil user and non-persisted or non-article records" do
      user = tag_moderator_for(channel)
      expect(described_class.allowed?(nil, article)).to be(false)
      expect(described_class.allowed?(user, build(:article, tags: channel))).to be(false)
      expect(described_class.allowed?(user, nil)).to be(false)
    end

    it "loses access immediately after the role is revoked" do
      user = tag_moderator_for(channel)
      expect(described_class.allowed?(user, article)).to be(true)
      user.remove_role(:tag_moderator, Tag.find_by(name: channel))
      expect(described_class.allowed?(user, article)).to be(false)
    end
  end

  describe ".enabled?" do
    it "follows the feature flag" do
      expect(described_class.enabled?).to be(true)
      FeatureFlag.disable(described_class::FLAG)
      expect(described_class.enabled?).to be(false)
    end
  end

  describe "Opini::Moderation.channel_moderator?" do
    it "shares the channel rule and ignores the flag" do
      FeatureFlag.disable(described_class::FLAG)
      user = tag_moderator_for(channel)
      expect(Opini::Moderation.channel_moderator?(article, user)).to be(true)
      expect(Opini::Moderation.channel_moderator?(article, tag_moderator_for(other_channel))).to be(false)
    end
  end
end
