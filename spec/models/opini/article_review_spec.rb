require "rails_helper"

# Fork Opini Portal (F7a): model antrean tinjauan dan riwayatnya.
RSpec.describe Opini::ArticleReview do
  let(:author) { create(:user) }
  let(:article) { create(:article, user: author, published: false) }

  def build_review(**attrs)
    described_class.new({ article: article, author: author, state: "menunggu_tinjauan",
                          submitted_at: Time.current }.merge(attrs))
  end

  it "is valid with the required attributes and defaults round to 1" do
    review = build_review
    expect(review).to be_valid
    review.save!
    expect(review.reload.round).to eq(1)
  end

  it "rejects unknown states" do
    expect(build_review(state: "pending")).not_to be_valid
  end

  it "requires submitted_at" do
    expect(build_review(submitted_at: nil)).not_to be_valid
  end

  it "allows only one review per article" do
    build_review.save!
    expect(build_review).not_to be_valid
    expect { build_review.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "filters pending reviews and channels" do
    pending = build_review(channel: "opini")
    pending.save!
    other = described_class.create!(article: create(:article, published: false), author: author,
                                    state: "perlu_revisi", submitted_at: Time.current, channel: "ekonomi")

    expect(described_class.pending).to contain_exactly(pending)
    expect(described_class.for_channels(%w[ekonomi])).to contain_exactly(other)
  end

  it "is removed together with its article (FK cascade) and keeps no orphan events" do
    review = build_review
    review.save!
    Opini::ArticleReviewEvent.create!(article: article, article_review: review, kind: "diajukan", round: 1)

    article.destroy!

    expect(described_class.exists?(review.id)).to be(false)
    expect(Opini::ArticleReviewEvent.where(article_id: article.id)).to be_empty
  end

  it "is reachable from the article" do
    review = build_review
    review.save!
    expect(article.reload.opini_review).to eq(review)
  end
end
