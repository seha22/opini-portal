require "rails_helper"

# Fork Opini Portal (F7d): notifikasi lonceng peninjau di /notifications.
RSpec.describe "Opini reviewer notifications" do
  let(:author) { create(:user, name: "Elon <b>Penulis</b>") }
  let(:admin) { create(:user, :admin) }
  let(:article) { opini_submitted_article(author, title: "Opini <script>alert(1)</script> Harga") }

  before do
    opini_create_channels!
    opini_enable_review!
    admin
    Opini::Review::ReviewerNotifier.deliver(article.opini_review_events.order(:id).last)
    sign_in admin
  end

  after { opini_remove_review_flag! }

  it "shows the submission with links to the item and the queue" do
    get "/notifications"

    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    node = html.at_css("[data-review-queue='diajukan']")
    # Locale respons mengikuti pengaturan komunitas; rangkaian id/en diperiksa lewat kunci i18n yang sama.
    expect(node.text).to include(author.name, "Opini")
    expect(response.body).to include(I18n.t("opini.review.notification.queue_open"))
    expect(html.css("a[href='#{opini_review_path(article.id)}']")).not_to be_empty
    expect(html.css("a[href='#{opini_reviews_path}']")).not_to be_empty
  end

  it "escapes the submitter name and the title" do
    get "/notifications"

    expect(response.body).not_to include("<script>alert(1)</script>")
    expect(response.body).not_to include("<b>Penulis</b>")
    expect(response.body).to include("&lt;b&gt;Penulis&lt;/b&gt;")
  end

  it "shows nothing to the author" do
    sign_in author
    get "/notifications"

    expect(response.body).not_to include("data-review-queue")
  end
end
