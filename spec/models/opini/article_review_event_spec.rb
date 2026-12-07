require "rails_helper"

# Fork Opini Portal (F7a): riwayat tinjauan (append-only).
RSpec.describe Opini::ArticleReviewEvent do
  let(:article) { create(:article, published: false) }

  def build_event(**attrs)
    described_class.new({ article: article, kind: "perlu_revisi", round: 1 }.merge(attrs))
  end

  it "accepts known kinds" do
    %w[diajukan diajukan_ulang ditarik perlu_revisi ditolak disetujui dikembalikan_ke_draf
       trust_diberikan trust_dicabut].each do |kind|
      expect(build_event(kind: kind)).to be_valid
    end
  end

  it "rejects unknown kinds" do
    expect(build_event(kind: "approved")).not_to be_valid
  end

  it "limits the note to 2000 characters" do
    expect(build_event(note: "a" * 2000)).to be_valid
    expect(build_event(note: "a" * 2001)).not_to be_valid
  end

  it "accepts only reason codes from Opini::Review::Reasons" do
    expect(build_event(reason_codes: %w[sumber_kurang judul_menyesatkan])).to be_valid
    expect(build_event(reason_codes: %w[sumber_kurang bukan_kode])).not_to be_valid
  end

  it "defaults reason_codes to an empty array" do
    event = build_event
    event.save!
    expect(event.reload.reason_codes).to eq([])
  end

  it "survives the deletion of its review (article_review_id is nullified)" do
    review = Opini::ArticleReview.create!(article: article, author: article.user, state: "menunggu_tinjauan",
                                          submitted_at: Time.current)
    event = build_event(article_review: review, kind: "diajukan")
    event.save!

    review.delete

    expect(event.reload.article_review_id).to be_nil
  end

  it "is append-only once saved" do
    event = build_event
    event.save!
    expect { event.update!(note: "ubah catatan yang sudah tersimpan") }.to raise_error(ActiveRecord::ReadOnlyRecord)
  end
end
