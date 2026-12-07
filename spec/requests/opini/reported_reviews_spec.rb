require "rails_helper"

RSpec.describe "Moderasi artikel yang dilaporkan" do
  let(:admin) { create(:user, :admin) }
  let(:channel_moderator) { opini_channel_moderator }
  let(:article) { create(:article, tags: opini_review_channel) }
  let(:outside) { create(:article, tags: Opini::Setup::CHANNELS.second[:slug]) }
  let(:report) { create(:feedback_message, :abuse_report, reported_url: URL.url(article.path)) }
  let(:feedback) { { reason_codes: ["sumber_kurang"], note: opini_valid_note } }

  before do
    opini_create_channels!
    report
    create(:vomit_reaction, reactable: outside)
    opini_enable_review!
  end

  after { opini_remove_review_flag! }

  it "membatasi daftar dan kedua aksi berdasarkan kanal" do
    sign_in channel_moderator
    get "/mod/tinjauan", params: { status: "dilaporkan" }

    expect(response).to have_http_status(:ok)
    expect(response.headers["Cache-Control"]).to include("no-store")
    expect(response.body).to include(article.title)
    expect(response.body).not_to include(outside.title)
    expect { post "/mod/tinjauan/#{outside.id}/tandai-laporan" }.to raise_error(ActiveRecord::RecordNotFound)
    expect do
      post "/mod/tinjauan/#{outside.id}/kembalikan-ke-draf", params: feedback
    end.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "menampilkan formulir catatan dan opsi pencabutan hanya untuk staf" do
    sign_in channel_moderator
    get "/mod/tinjauan/#{article.id}/laporan"
    expect(response).to have_http_status(:ok)
    form = Nokogiri::HTML(response.body).at_css("form[action$='/kembalikan-ke-draf']")
    expect(form.at_css("textarea[name='note'][required]")).to be_present
    expect(form.at_css("input[name='revoke_trust']")).to be_nil

    sign_in admin
    get "/mod/tinjauan/#{article.id}/laporan"
    expect(Nokogiri::HTML(response.body).at_css("input[name='revoke_trust']")).to be_present
  end

  it "menandai laporan melalui riwayat tanpa membuat tinjauan atau mengubah laporan" do
    sign_in admin
    expect do
      post "/mod/tinjauan/#{article.id}/tandai-laporan"
    end.not_to change(Opini::ArticleReview, :count)

    expect(report.reload.status).to eq("Open")
    event = article.opini_review_events.last
    expect(event).to have_attributes(kind: "laporan_ditinjau", actor_id: admin.id, article_review_id: nil)
    expect(article.reload).to be_published
    follow_redirect!
    table = Nokogiri::HTML(response.body).at_css(".opini-review__table")
    expect(table.at_css("a[href='/mod/tinjauan/#{article.id}/laporan']")).to be_nil
  end

  it "menurunkan artikel, membuka revisi dan mengirim notifikasi dan surel dengan catatan" do
    sign_in admin
    post "/mod/tinjauan/#{article.id}/kembalikan-ke-draf", params: feedback

    expect(response).to redirect_to("/mod/tinjauan?status=dilaporkan")
    expect(article.reload).not_to be_published
    expect(article.opini_review.state).to eq("perlu_revisi")
    event = article.opini_review_events.find_by!(kind: "dikembalikan_ke_draf")
    expect do
      Opini::ReviewNotifyWorker.new.perform(event.id)
    end.to have_enqueued_mail(Opini::ReviewMailer, :dikembalikan_ke_draf)
    notification = Notification.find_by!(user_id: article.user_id, notifiable: article, action: "OpiniReview")
    expect(notification.json_data.to_s).to include(opini_valid_note)
  end

  it "mewajibkan alasan dan catatan serta menolak pencabutan status lulus oleh moderator kanal" do
    sign_in channel_moderator
    article.user.add_role(:opini_trusted_writer)
    post "/mod/tinjauan/#{article.id}/kembalikan-ke-draf", params: feedback.merge(note: "")
    expect(article.reload).to be_published
    post "/mod/tinjauan/#{article.id}/kembalikan-ke-draf", params: feedback.merge(reason_codes: [])
    expect(article.reload).to be_published
    post "/mod/tinjauan/#{article.id}/kembalikan-ke-draf", params: feedback.merge(revoke_trust: "1")
    expect(article.reload).to be_published
    expect(Opini::Review.role_names(article.user)).to include("opini_trusted_writer")
  end

  it "mengizinkan admin mencabut status lulus sekaligus mengembalikan artikel ke draf" do
    sign_in admin
    article.user.add_role(:opini_trusted_writer)
    post "/mod/tinjauan/#{article.id}/kembalikan-ke-draf", params: feedback.merge(revoke_trust: "1")

    expect(article.reload).not_to be_published
    expect(Opini::Review.role_names(article.user)).not_to include("opini_trusted_writer")
  end

  it "menutup aksi saat fitur dimatikan" do
    opini_remove_review_flag!
    sign_in admin
    expect { post "/mod/tinjauan/#{article.id}/tandai-laporan" }.to raise_error(ActiveRecord::RecordNotFound)
    expect do
      post "/mod/tinjauan/#{article.id}/kembalikan-ke-draf", params: feedback
    end.to raise_error(ActiveRecord::RecordNotFound)
  end
end
