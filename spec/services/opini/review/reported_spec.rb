require "rails_helper"

RSpec.describe Opini::Review::Reported do
  include ActiveSupport::Testing::TimeHelpers

  let(:reviewer) { create(:user, :admin) }
  let(:article) { create(:article, tags: opini_review_channel) }
  let(:other) { create(:article, user: article.user) }

  before do
    opini_create_channels!
    article
    other
    opini_enable_review!
  end

  after { opini_remove_review_flag! }

  def report_for(record, **attributes)
    values = { reported: record, reported_url: URL.url(record.path) }.merge(attributes)
    create(:feedback_message, :abuse_report, **values)
  end

  it "menjumlahkan laporan terbuka dan vomit yang berlaku, lalu mengurutkan berdasarkan jumlah" do
    report_for(article)
    legacy_report = report_for(article, reported_url: "#{article.path}/?lapor=1#bagian")
    legacy_report.update_columns(reported_id: nil, reported_type: nil)
    create(:vomit_reaction, reactable: article, status: "confirmed")
    create(:vomit_reaction, reactable: other, status: "valid")

    results = described_class.page(reviewer)[:articles]
    expect(results.map { |row| [row.id, row.signal_count] }).to eq([[article.id, 3], [other.id, 1]])
  end

  it "mengabaikan laporan profil, URL luar, path turunan, laporan selesai dan vomit kedaluwarsa atau invalid" do
    report_for(article, status: "Resolved")
    report_for(article, status: "Invalid")
    report_for(article, reported: nil, reported_url: "https://external.example#{article.path}", offender: article.user)
    report_for(article, reported: nil, reported_url: "#{article.path}/extra", offender: article.user)
    create(:feedback_message, :abuse_report, reported: article.user, reported_url: "/#{article.user.username}")
    report_for(article, feedback_type: "bug-reports", category: "bug")
    create(:vomit_reaction, reactable: article, created_at: 31.days.ago)
    create(:vomit_reaction, reactable: article, status: "invalid")

    expect(described_class.count(reviewer)).to eq(0)
  end

  it "mengabaikan tulisan yang belum tayang atau masih terjadwal" do
    article.update_columns(published: false)
    other.update_columns(published_at: 1.day.from_now)
    report_for(article)
    report_for(other)

    expect(described_class.count(reviewer)).to eq(0)
  end

  it "membuka kembali hanya jika muncul sinyal baru setelah keputusan terakhir" do
    # freeze_time memotong usec sehingga artikel baru bisa "terbit di masa depan"; mundurkan dulu.
    article.update_columns(published_at: 1.day.ago)
    freeze_time do
      report_for(article, created_at: 1.hour.ago)
      expect(described_class.mark_reviewed(reviewer, article)).to be_success
      expect(described_class.count(reviewer)).to eq(0)
      expect(described_class.mark_reviewed(reviewer, article)).not_to be_success
    end

    travel 1.second do
      create(:vomit_reaction, reactable: article)
      expect(described_class.page(reviewer)[:articles].map(&:id)).to eq([article.id])
    end
  end
end
