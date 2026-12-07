require "rails_helper"

RSpec.describe Opini::Review::Trust do
  let(:author) { create(:user, created_at: 3.days.ago) }
  let(:admin) { create(:user, :admin) }

  before { opini_create_channels! }

  def approved_reviews(user, count)
    count.times do
      article = create(:article, user: user, published: true)
      Opini::ArticleReview.create!(article: article, author: user, state: "disetujui", submitted_at: 1.day.ago,
                                   reviewed_at: 1.hour.ago)
    end
  end

  def trusted?(user)
    Opini::Review.role_names(user).include?("opini_trusted_writer")
  end

  describe ".maybe_graduate!" do
    it "grants the role after three approvals and records trust_diberikan once" do
      approved_reviews(author, 3)

      expect(described_class.maybe_graduate!(author)).to be(true)
      expect(trusted?(author)).to be(true)
      expect(described_class.maybe_graduate!(author)).to be(false)
      expect(Opini::ArticleReviewEvent.where(kind: "trust_diberikan").count).to eq(1)
    end

    it "waits for the third approval" do
      approved_reviews(author, 2)
      expect(described_class.maybe_graduate!(author)).to be(false)
      expect(trusted?(author)).to be(false)
    end

    it "holds authors with a rejection in the last 90 days" do
      approved_reviews(author, 3)
      rejected = create(:article, user: author, published: false)
      Opini::ArticleReview.create!(article: rejected, author: author, state: "ditolak", submitted_at: 80.days.ago,
                                   reviewed_at: 80.days.ago)
      expect(described_class.maybe_graduate!(author)).to be(false)
    end

    it "holds limited, warned or suspended authors" do
      approved_reviews(author, 3)
      %i[limited warned suspended].each do |role|
        author.add_role(role)
        expect(described_class.maybe_graduate!(author)).to be(false), role.to_s
        author.remove_role(role)
      end
    end

    it "holds accounts younger than 24 hours" do
      young = create(:user)
      approved_reviews(young, 3)
      expect(described_class.maybe_graduate!(young)).to be(false)
    end
  end

  describe ".grant! and .revoke!" do
    it "adds and removes the role with events on the latest article" do
      article = create(:article, user: author, published: true)

      described_class.grant!(author, actor: admin)
      expect(trusted?(author)).to be(true)

      described_class.revoke!(author, actor: admin)
      expect(trusted?(author)).to be(false)
      expect(Opini::ArticleReviewEvent.where(article: article).order(:id).pluck(:kind, :actor_id))
        .to eq([["trust_diberikan", admin.id], ["trust_dicabut", admin.id]])
    end

    it "works for users without articles (no event)" do
      described_class.grant!(author, actor: admin)
      expect(trusted?(author)).to be(true)
      expect(Opini::ArticleReviewEvent.count).to eq(0)
    end
  end

  describe ".grandfather!" do
    it "grants the role to authors with enough published full posts and returns the count" do
      veteran = create(:user)
      create(:article, user: veteran, published: true)
      prolific = create(:user)
      create_list(:article, 2, user: prolific, published: true)
      drafter = create(:user)
      create(:article, user: drafter, published: false)
      banned = create(:user, :suspended)
      create(:article, user: banned, published: true)

      expect(described_class.grandfather!(min_published: 2)).to eq(1)
      expect(trusted?(prolific)).to be(true)
      expect(trusted?(veteran)).to be(false)

      expect(described_class.grandfather!).to eq(1)
      expect(trusted?(veteran)).to be(true)
      expect(trusted?(drafter)).to be(false)
      expect(trusted?(banned)).to be(false)
    end
  end
end
