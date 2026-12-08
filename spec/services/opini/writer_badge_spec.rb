require "rails_helper"

RSpec.describe Opini::WriterBadge, sidekiq: :fake do
  let(:author) { create(:user, created_at: 61.days.ago, github_username: nil, twitter_username: nil) }

  before do
    allow(FeatureFlag).to receive(:enabled?).with(described_class::FLAG).and_return(true)
  end

  describe ".candidates" do
    let(:articles) { create_list(:article, 5, user: author, with_main_image: false) }

    before do
      articles.first(2).each { |article| article.update_columns(featured: true) }
      author.profile.update!(summary: "Menulis tentang ruang publik.", website_url: "https://example.com")
    end

    it "lists eligible authors without granting any achievements when F8 is off" do
      allow(FeatureFlag).to receive(:enabled?).with(Opini::Curation::FLAG).and_return(false)
      expect { expect(described_class.candidates).to eq([author]) }.not_to change(BadgeAchievement, :count)
    end

    it "counts an Artikel Utama as one curated article when F8 is on" do
      allow(FeatureFlag).to receive(:enabled?).with(Opini::Curation::FLAG).and_return(true)
      Opini::ArticleCuration.create!(article: articles.first, headline_at: Time.current)
      expect(described_class.candidates).to include(author)

      articles.second.update_columns(featured: false)
      expect(described_class.candidates).not_to include(author)
    end

    it "excludes accounts younger than 60 days" do
      author.update_columns(created_at: 59.days.ago)
      expect(described_class.candidates).not_to include(author)
    end

    it "excludes scheduled and draft articles from the published count" do
      articles.last.update_columns(published_at: 1.day.from_now)
      create(:article, user: author, published: false, with_main_image: false)
      expect(described_class.candidates).not_to include(author)
    end

    it "does not count short status posts as articles" do
      articles.last.update_columns(type_of: :status)
      expect(described_class.candidates).not_to include(author)
    end

    %i[suspended spam comment_suspended].each do |role|
      it "excludes authors with the #{role} role" do
        author.add_role(role)
        expect(described_class.candidates).not_to include(author)
      end
    end

    it "excludes profiles missing a name, an image, a summary or a link" do
      author.update_columns(name: " ")
      expect(described_class.candidates).not_to include(author)
      author.update_columns(name: "Nama Penulis", profile_image: nil)
      expect(described_class.candidates).not_to include(author)
      author.update_columns(profile_image: "author.png")
      author.profile.update!(summary: nil)
      expect(described_class.candidates).not_to include(author)
      author.profile.update!(summary: "Penulis", website_url: nil)
      expect(described_class.candidates).not_to include(author)
    end

    it "accepts a social handle in place of a website" do
      author.profile.update!(website_url: nil)
      author.update_columns(github_username: "penulis")
      expect(described_class.candidates).to include(author)
    end

    it "accepts a URL in a configured public profile field" do
      field = create(:profile_field, label: "LinkedIn")
      author.profile.update!(website_url: nil, data: { field.attribute_name => "https://www.linkedin.com/in/penulis/" })
      expect(described_class.candidates).to include(author)
    end

    it "omits authors who already hold the badge" do
      badge = create(:badge, slug: described_class::SLUG)
      create(:badge_achievement, badge: badge, user: author)
      expect(described_class.candidates).not_to include(author)
    end
  end

  describe "manual badge changes" do
    let!(:badge) { create(:badge, slug: described_class::SLUG) }

    before do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      author.notification_setting.update!(email_badge_notifications: false)
    end

    after { RequestStore.clear! }

    it "awards once with an Indonesian message and keeps F7 trust separate" do
      expect { described_class.award!(author) }.to change(badge.badge_achievements, :count).by(1)
      expect(described_class.award!(author).code).to eq(:already_awarded)
      expect(badge.badge_achievements.sole.rewarding_context_message).to include("Penulis Terpercaya")
      expect(author.roles.pluck(:name)).not_to include("opini_trusted_writer")
      expect(BadgeAchievements::SendEmailNotificationWorker.jobs).to be_empty
    end

    it "refreshes the holder set and fragment token on award and revoke" do
      expect(described_class.holder?(author.id)).to be(false)
      expect { described_class.award!(author) }.to change(described_class, :cache_token)
      expect(described_class.holder?(author.id)).to be(true)
      expect(EdgeCache::PurgeByKeyWorker.jobs.last["args"]).to eq([[described_class::SURROGATE_KEY], ["/"]])

      expect { described_class.revoke!(author, reason: "Pelanggaran pedoman") }
        .to change(described_class, :cache_token)
      expect(described_class.holder?(author.id)).to be(false)
      expect(described_class.revoke!(author).code).to eq(:not_awarded)
    end

    it "also refreshes caches for changes through Forem's existing badge management" do
      expect(described_class.holder?(author.id)).to be(false)
      BadgeAchievements::BadgeAwardWorker.new.perform([author.username], badge.slug, "Selamat!")
      expect(described_class.holder?(author.id)).to be(true)

      badge.badge_achievements.sole.destroy!
      expect(described_class.holder?(author.id)).to be(false)
    end

    it "rechecks uniqueness when inserting an award that passed an earlier validation" do
      waiting_award = build(:badge_achievement, badge: badge, user: author)
      expect(waiting_award).to be_valid
      described_class.award!(author)

      expect(waiting_award.save(validate: false)).to be(false)
      expect(badge.badge_achievements.count).to eq(1)
    end

    it "refreshes membership when an admin renames the badge slug" do
      create(:badge_achievement, badge: badge, user: author)
      expect(described_class.holder?(author.id)).to be(true)

      badge.update!(slug: "penulis-lama")
      expect(described_class.holder?(author.id)).to be(false)
      badge.update!(slug: described_class::SLUG)
      expect(described_class.holder?(author.id)).to be(true)
    end
  end
end
