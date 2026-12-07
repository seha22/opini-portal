require "rails_helper"

# Fork Opini Portal (F7b): notifikasi in-app status tinjauan di /notifications.
RSpec.describe "Opini review notifications" do
  let(:author) { create(:user) }
  let(:admin) { create(:user, :admin) }
  let(:article) { opini_submitted_article(author, title: "Opini Tentang Harga") }
  let(:internal) { "RAHASIA-INTERNAL" }

  before do
    opini_create_channels!
    opini_enable_review!
    sign_in author
  end

  after { opini_remove_review_flag! }

  def deliver_last_event
    Opini::Review::Notifier.deliver(article.opini_review_events.order(:id).last)
  end

  it "renders a revision request with reasons, note excerpt and the editor link" do
    allow(User).to receive(:staff_account).and_return(admin)
    note = "#{opini_valid_note} <em>teks biasa</em>"
    Opini::Review::RequestRevision.call(admin, article, reason_codes: %w[sumber_kurang], note: note,
                                                        internal_note: internal)
    deliver_last_event
    get "/notifications"

    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    node = html.at_css("[data-review-status='perlu_revisi']")
    expect(node.text).to include("Opini Tentang Harga")
    content = node.ancestors(".notification").first
    expect(content.text).to include(note, Opini::Review::Reasons.label("sumber_kurang"))
    expect(content.at_css("em")).to be_nil
    expect(html.css("a[href='#{article.path}/edit']")).not_to be_empty
    expect(response.body).not_to include(internal)
    expect(response.body).not_to include(admin.username)
  end

  it "shows the waiting confirmation and then replaces it with the decision" do
    deliver_last_event
    get "/notifications"
    expect(response.body).to include("data-review-status=\"menunggu_tinjauan\"")

    Opini::Review::Reject.call(admin, article, reason_codes: %w[pelanggaran_pedoman], note: opini_valid_note)
    deliver_last_event
    get "/notifications"

    expect(response.body).not_to include("data-review-status=\"menunggu_tinjauan\"")
    expect(response.body).to include("data-review-status=\"ditolak\"")
  end

  it "links an approval to the published post and graduation renders too" do
    Opini::Review::Approve.call(admin, article)
    deliver_last_event
    Opini::Review::Trust.grant!(author, actor: admin, article: article.reload)
    Opini::Review::Notifier.deliver(article.opini_review_events.order(:id).last)
    get "/notifications"
    html = Nokogiri::HTML(response.body)

    expect(html.at_css("[data-review-status='disetujui'] a[href='#{article.path}']")).to be_present
    expect(html.at_css("[data-review-status='trust_diberikan']")).to be_present
  end

  it "does not break the page for other users" do
    deliver_last_event
    sign_in create(:user)
    get "/notifications"

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("data-review-status")
  end

  # Controller notifikasi upstream sengaja tidak diubah (jalur panas): notifikasi lama tetap tampil
  # sebagai riwayat setelah fitur dimatikan.
  it "tetap merender notifikasi tinjauan lama ketika fitur dimatikan" do
    deliver_last_event
    opini_remove_review_flag!

    get "/notifications"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("data-review-status")
  end
end
