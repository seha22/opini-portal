require "rails_helper"

# Fork Opini Portal (F7a): aturan antrean tinjauan (rencana F7 bag. 3).
RSpec.describe Opini::Review do
  let(:channel) { Opini::Setup::CHANNELS.first[:slug] }
  let(:other_channel) { Opini::Setup::CHANNELS.last[:slug] }
  let(:author) { create(:user) }
  let(:draft) { create(:article, user: author, published: false, tags: "#{channel}, topik") }

  before do
    Opini::Setup::CHANNELS.each { |c| create(:tag, name: c[:slug], supported: true) }
  end

  after { FeatureFlag.remove(described_class::FLAG) if FeatureFlag.exist?(described_class::FLAG) }

  def channel_moderator(name)
    create(:user).tap { |user| user.add_role(:tag_moderator, Tag.find_by(name: name)) }
  end

  def review_for(article, state:, reviewed_at: nil)
    Opini::ArticleReview.create!(article: article, author: article.user, state: state,
                                 submitted_at: 2.days.ago, reviewed_at: reviewed_at)
  end

  describe ".enabled?" do
    it "is off while the :opini_review flag is off (default)" do
      expect(described_class.enabled?).to be(false)
    end

    it "is on when the flag is on" do
      FeatureFlag.enable(described_class::FLAG)
      expect(described_class.enabled?).to be(true)
    end

    it "is off when OPINI_REVIEW_ENABLED=false even if the flag is on (emergency switch)" do
      FeatureFlag.enable(described_class::FLAG)
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("OPINI_REVIEW_ENABLED").and_return("false")
      expect(described_class.enabled?).to be(false)
    end
  end

  describe ".exempt?" do
    it "holds a brand-new writer" do
      expect(described_class.exempt?(author, draft)).to be(false)
    end

    %i[admin super_admin super_moderator trusted].each do |role|
      it "lets #{role} through" do
        author.add_role(role)
        expect(described_class.exempt?(author, draft)).to be(true)
      end
    end

    it "lets any tag moderator through" do
      author.add_role(:tag_moderator, create(:tag, name: "lain"))
      expect(described_class.exempt?(author, draft)).to be(true)
    end

    it "reads roles from the database, not from the role cache" do
      expect(described_class.exempt?(author, draft)).to be(false)
      author.add_role(:admin)
      expect(described_class.exempt?(User.find(author.id), draft)).to be(true)
    end

    it "lets a graduated writer through" do
      author.add_role(described_class::TRUST_ROLE)
      expect(described_class.exempt?(author, draft)).to be(true)
    end

    it "holds a graduated writer who is limited or warned" do
      author.add_role(described_class::TRUST_ROLE)
      author.add_role(:limited)
      expect(described_class.exempt?(author, draft)).to be(false)
    end

    it "holds a graduated writer with a rejection in the last 30 days" do
      author.add_role(described_class::TRUST_ROLE)
      review_for(create(:article, user: author, published: false), state: "ditolak", reviewed_at: 10.days.ago)
      expect(described_class.exempt?(author, draft)).to be(false)
    end

    it "lets a graduated writer through when the rejection is older than 30 days" do
      author.add_role(described_class::TRUST_ROLE)
      review_for(create(:article, user: author, published: false), state: "ditolak", reviewed_at: 31.days.ago)
      expect(described_class.exempt?(author, draft)).to be(true)
    end

    it "lets an article that was approved before through (republish)" do
      review_for(draft, state: "disetujui")
      expect(described_class.exempt?(author, draft)).to be(true)
    end

    it "lets an article that was published before the flag through (unpublished then republished)" do
      published = create(:article, user: author, published: true)
      Articles::Unpublish.call(author, published)
      expect(published.reload.published).to be(false)
      expect(described_class.exempt?(author, published)).to be(true)
    end

    it "holds an article returned to draft by a reviewer even if it was published before" do
      published = create(:article, user: author, published: true)
      published.update_columns(published: false)
      review_for(published, state: "perlu_revisi")
      expect(described_class.exempt?(author, published)).to be(false)
    end

    it "lets non full_post content (status) through" do
      status = build(:article, user: author, type_of: "status", title: "Status singkat", body_markdown: "",
                               published: false)
      expect(described_class.exempt?(author, status)).to be(true)
    end
  end

  describe ".can_review?" do
    let(:pending_article) { draft }

    it "allows admins, super admins and super moderators on any channel" do
      %i[admin super_admin super_moderator].each do |role|
        reviewer = create(:user)
        reviewer.add_role(role)
        expect(described_class.can_review?(reviewer, pending_article)).to be(true), role.to_s
      end
    end

    it "allows a channel moderator on their channel only" do
      expect(described_class.can_review?(channel_moderator(channel), pending_article)).to be(true)
      expect(described_class.can_review?(channel_moderator(other_channel), pending_article)).to be(false)
    end

    it "forbids plain users and plain trusted users" do
      expect(described_class.can_review?(create(:user), pending_article)).to be(false)
      expect(described_class.can_review?(create(:user, :trusted), pending_article)).to be(false)
    end

    it "forbids the author and co-authors, even admins" do
      author.add_role(:admin)
      expect(described_class.can_review?(author, pending_article)).to be(false)

      co_author = create(:user)
      co_author.add_role(:admin)
      pending_article.update_columns(co_author_ids: [co_author.id])
      expect(described_class.can_review?(co_author, pending_article)).to be(false)
    end

    it "forbids spam or suspended staff" do
      admin = create(:user, :admin)
      admin.add_role(:suspended)
      expect(described_class.can_review?(admin, pending_article)).to be(false)
    end

    it "applies role revocation immediately" do
      moderator = channel_moderator(channel)
      expect(described_class.can_review?(moderator, pending_article)).to be(true)
      moderator.remove_role(:tag_moderator, Tag.find_by(name: channel))
      expect(described_class.can_review?(moderator, pending_article)).to be(false)
    end

    it "forbids nil" do
      expect(described_class.can_review?(nil, pending_article)).to be(false)
    end
  end

  describe ".reviewer?" do
    it "is true for staff and official channel moderators only" do
      expect(described_class.reviewer?(create(:user, :super_moderator))).to be(true)
      expect(described_class.reviewer?(channel_moderator(channel))).to be(true)
      expect(described_class.reviewer?(create(:user, :trusted))).to be(false)
      expect(described_class.reviewer?(create(:user))).to be(false)
      expect(described_class.reviewer?(nil)).to be(false)
    end
  end

  describe ".status_for" do
    it "maps the article and its review to a status" do
      expect(described_class.status_for(draft)).to eq(:draf)

      review = review_for(draft, state: "menunggu_tinjauan")
      expect(described_class.status_for(draft.reload)).to eq(:menunggu_tinjauan)

      review.update!(state: "perlu_revisi")
      expect(described_class.status_for(draft.reload)).to eq(:perlu_revisi)

      review.update!(state: "ditolak")
      expect(described_class.status_for(draft.reload)).to eq(:ditolak)

      expect(described_class.status_for(create(:article, user: author))).to eq(:terbit)
      scheduled = create(:article, user: author, published_at: 2.days.from_now)
      expect(described_class.status_for(scheduled)).to eq(:terjadwal)
    end
  end

  describe ".digest" do
    it "changes when the title or body changes" do
      original = described_class.digest(draft)
      expect(original).to match(/\A\h{64}\z/)
      draft.title = "#{draft.title} baru"
      expect(described_class.digest(draft)).not_to eq(original)
    end

    # Fork Opini Portal (F7b): digest mencakup cover, lead, dan tag agar penyuntingan saat menunggu terdeteksi.
    it "changes when the cover, description, or tags change" do
      original = described_class.digest(draft)

      { main_image: "https://example.com/baru.jpg", description: "Lead baru", cached_tag_list: "lain, topik" }
        .each do |attribute, value|
        changed = draft.dup
        changed.public_send(:"#{attribute}=", value)
        expect(described_class.digest(changed)).not_to eq(original), "#{attribute} tidak memengaruhi digest"
      end
    end

    it "ignores the order of tags" do
      draft.cached_tag_list = "b, a"
      first = described_class.digest(draft)
      draft.cached_tag_list = "a, b"

      expect(described_class.digest(draft)).to eq(first)
    end
  end
end
