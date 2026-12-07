require "rails_helper"

# Fork Opini Portal (F7b): layar peninjau /mod/tinjauan.
RSpec.describe "Opini review screens" do
  let(:channel_a) { Opini::Setup::CHANNELS.first[:slug] }
  let(:channel_b) { Opini::Setup::CHANNELS.second[:slug] }
  let(:author) { create(:user) }
  let(:admin) { create(:user, :admin) }
  let(:super_mod) { create(:user, :super_moderator) }
  let(:mod_a) { opini_channel_moderator(channel_a) }
  let(:mod_b) { opini_channel_moderator(channel_b) }
  let(:article_a) { opini_submitted_article(author, title: "Judul Kanal Satu", tag_list: "#{channel_a}, topik") }
  let(:article_b) do
    opini_submitted_article(create(:user), title: "Judul Kanal Dua", tag_list: "#{channel_b}, topik")
  end

  before do
    opini_create_channels!
    opini_enable_review!
    article_a
    article_b
  end

  after { opini_remove_review_flag! }

  # ApplicationController#not_found melempar RecordNotFound (pola request spec Forem).
  def expect_404(verb, path, **options)
    expect { public_send(verb, path, **options) }.to raise_error(ActiveRecord::RecordNotFound)
  end

  describe "access" do
    it "404s for everyone when the flag is off" do
      opini_remove_review_flag!
      sign_in admin

      expect_404(:get, "/mod/tinjauan")
      expect_404(:get, "/mod/tinjauan/#{article_a.id}")
      expect_404(:post, "/mod/tinjauan/#{article_a.id}/setujui")
      expect(article_a.reload.published).to be(false)
    end

    it "routes /mod/tinjauan to the queue, not to the /mod/:tag tag page" do
      sign_in admin
      get "/mod/tinjauan"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("opini-review")
    end

    it "asks anonymous visitors to sign in" do
      get "/mod/tinjauan"

      expect(response).not_to be_successful
    end

    it "404s for ordinary, trusted-only and suspended users and for the author" do
      [create(:user), create(:user, :trusted), create(:user, :suspended), author].each do |user|
        sign_in user
        expect_404(:get, "/mod/tinjauan")
        expect_404(:get, "/mod/tinjauan/#{article_a.id}")
      end
    end

    it "lets admins, super moderators and channel moderators see the index" do
      [admin, super_mod, mod_a].each do |user|
        sign_in user
        get "/mod/tinjauan"

        expect(response).to have_http_status(:ok)
      end
    end

    it "sends Cache-Control: no-store" do
      sign_in admin
      get "/mod/tinjauan"
      expect(response.headers["Cache-Control"]).to include("no-store")

      get "/mod/tinjauan/#{article_a.id}"
      expect(response.headers["Cache-Control"]).to include("no-store")
    end
  end

  describe "GET /mod/tinjauan" do
    it "lists waiting posts by default, oldest first, for staff across channels" do
      sign_in admin
      get "/mod/tinjauan"

      expect(response.body).to include("Judul Kanal Satu", "Judul Kanal Dua")
      expect(response.body.index("Judul Kanal Satu")).to be < response.body.index("Judul Kanal Dua")
    end

    it "shows only the channel moderator's own channel and ignores a foreign channel filter" do
      sign_in mod_a
      get "/mod/tinjauan"
      expect(response.body).to include("Judul Kanal Satu")
      expect(response.body).not_to include("Judul Kanal Dua")

      get "/mod/tinjauan", params: { tag: channel_b }
      expect(response.body).not_to include("Judul Kanal Dua")
    end

    it "also shows posts in the moderator's channel when it is not the first channel on the post" do
      both = opini_submitted_article(create(:user), title: "Judul Dua Kanal", tag_list: "#{channel_a}, #{channel_b}")
      sign_in mod_b
      get "/mod/tinjauan"

      expect(both.opini_review.channel).to eq(channel_a)
      expect(response.body).to include("Judul Dua Kanal")
    end

    it "lets staff filter by channel and by posts without a channel" do
      no_channel = opini_submitted_article(create(:user), title: "Judul Tanpa Kanal", tag_list: "topik")
      no_channel.opini_review.update!(channel: nil)
      sign_in admin

      get "/mod/tinjauan", params: { tag: channel_b }
      expect(response.body).to include("Judul Kanal Dua")
      expect(response.body).not_to include("Judul Kanal Satu", "Judul Tanpa Kanal")

      get "/mod/tinjauan", params: { tag: "-" }
      expect(response.body).to include("Judul Tanpa Kanal")
      expect(response.body).not_to include("Judul Kanal Satu")
    end

    it "switches tabs between waiting, revision, rejected and history" do
      Opini::Review::RequestRevision.call(admin, article_a, reason_codes: %w[lainnya], note: opini_valid_note)
      Opini::Review::Reject.call(admin, article_b, reason_codes: %w[lainnya], note: opini_valid_note)
      sign_in admin

      get "/mod/tinjauan"
      expect(response.body).not_to include("Judul Kanal Satu", "Judul Kanal Dua")
      get "/mod/tinjauan", params: { status: "revisi" }
      expect(response.body).to include("Judul Kanal Satu")
      expect(response.body).not_to include("Judul Kanal Dua")
      get "/mod/tinjauan", params: { status: "ditolak" }
      expect(response.body).to include("Judul Kanal Dua")
      get "/mod/tinjauan", params: { status: "riwayat" }
      expect(response.body).to include("Judul Kanal Satu", "Judul Kanal Dua")
    end

    it "highlights waiting posts older than 24 hours (warning) and the 48 hour SLA (late)" do
      article_a.opini_review.update!(submitted_at: 49.hours.ago)
      article_b.opini_review.update!(submitted_at: 25.hours.ago)
      fresh = opini_submitted_article(create(:user), title: "Judul Segar")
      sign_in admin
      get "/mod/tinjauan"
      html = Nokogiri::HTML(response.body)

      row = ->(title) { html.css("[data-review-row]").detect { |r| r.text.include?(title) } }
      expect(row.call("Judul Kanal Satu")["class"]).to include("opini-review__row--late")
      expect(row.call("Judul Kanal Dua")["class"]).to include("opini-review__row--warn")
      expect(row.call("Judul Segar")["class"]).not_to match(/--late|--warn/)
      expect(fresh).to be_present
    end

    it "shows author stats, round and the curator note marker" do
      create(:article, user: author)
      article_a.update_columns(curator_note: "Mohon cek angka")
      sign_in admin
      get "/mod/tinjauan"
      row = Nokogiri::HTML(response.body).css("[data-review-row]").detect { |r| r.text.include?("Judul Kanal Satu") }

      expect(row.at_css("[data-review-note]")).to be_present
      expect(row.at_css("[data-review-round]").text).to include("1")
      expect(row.text).to include(author.username)
    end

    it "paginates 50 per page" do
      51.times { opini_submitted_article(author) }
      sign_in admin

      get "/mod/tinjauan"
      expect(Nokogiri::HTML(response.body).css("[data-review-row]").size).to eq(50)
      expect(response.body).to include("page=2")
      get "/mod/tinjauan", params: { page: 2 }
      expect(Nokogiri::HTML(response.body).css("[data-review-row]").size).to eq(3)
    end

    it "shows the history events with the reviewer name" do
      Opini::Review::Approve.call(admin, article_a)
      sign_in admin
      get "/mod/tinjauan", params: { status: "riwayat" }

      expect(response.body).to include(admin.username)
    end

    it "menyembunyikan keputusan atas tulisan sendiri dari riwayat peninjau" do
      Opini::Review::RequestRevision.call(admin, article_a, reason_codes: %w[lainnya], note: opini_valid_note)
      author.add_role(:super_moderator)
      sign_in author

      get "/mod/tinjauan", params: { status: "riwayat" }

      expect(response.body).not_to include("Judul Kanal Satu", admin.username)
    end
  end

  describe "GET /mod/tinjauan/:id" do
    before { article_a.update_columns(curator_note: "Catatan untuk kurator") }

    it "shows the preview, checklist, curator note and the action forms to a reviewer" do
      sign_in mod_a
      get "/mod/tinjauan/#{article_a.id}"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Judul Kanal Satu", "Catatan untuk kurator")
      html = Nokogiri::HTML(response.body)
      expect(html.at_css("[data-review-checklist]")).to be_present
      expect(html.at_css("form[action='/mod/tinjauan/#{article_a.id}/setujui']")).to be_present
      expect(html.at_css("form[action='/mod/tinjauan/#{article_a.id}/revisi']")).to be_present
      expect(html.at_css("form[action='/mod/tinjauan/#{article_a.id}/tolak']")).to be_present
      expect(html.at_css("input[name=digest]")["value"]).to eq(Opini::Review.digest(article_a.reload))
    end

    it "404s for a moderator of another channel" do
      sign_in mod_b

      expect_404(:get, "/mod/tinjauan/#{article_a.id}")
    end

    it "renders the post body inside a safe container" do
      article_a.update_columns(processed_html: "<p>Isi aman</p><script>alert(1)</script><form><input></form>")
      sign_in admin
      get "/mod/tinjauan/#{article_a.id}"
      container = Nokogiri::HTML(response.body).at_css("[data-review-preview]")

      expect(container.text).to include("Isi aman")
      expect(container.at_css("script")).to be_nil
      expect(container.at_css("form, input")).to be_nil
    end

    it "shows internal notes and reviewer names in the round history to reviewers" do
      Opini::Review::RequestRevision.call(admin, article_a, reason_codes: %w[sumber_kurang], note: opini_valid_note,
                                                            internal_note: "Catatan antarperninjau")
      article_a.opini_review.update!(state: "menunggu_tinjauan")
      sign_in admin
      get "/mod/tinjauan/#{article_a.id}"

      expect(response.body).to include("Catatan antarperninjau", admin.username, opini_valid_note)
    end

    it "flags posts edited since they were submitted" do
      sign_in admin
      get "/mod/tinjauan/#{article_a.id}"
      expect(response.body).not_to include("data-review-edited")

      article_a.update_columns(body_markdown: "Isi yang sudah diubah penulis.")
      get "/mod/tinjauan/#{article_a.id}"
      expect(response.body).to include("data-review-edited")
    end

    it "shows the trust controls only to staff" do
      sign_in mod_a
      get "/mod/tinjauan/#{article_a.id}"
      expect(response.body).not_to include("/mod/tinjauan/penulis/")

      sign_in admin
      get "/mod/tinjauan/#{article_a.id}"
      expect(response.body).to include("/mod/tinjauan/penulis/#{author.id}/percaya")
    end
  end

  describe "decisions" do
    let(:digest) { Opini::Review.digest(article_a.reload) }

    it "menolak keputusan web tanpa digest" do
      sign_in admin

      post "/mod/tinjauan/#{article_a.id}/setujui"

      expect(response).to redirect_to(opini_review_path(article_a.id))
      expect(article_a.reload.opini_review).to be_menunggu_tinjauan
    end

    it "approves, optionally featuring the post, and redirects to the queue with a notice" do
      sign_in mod_a
      post "/mod/tinjauan/#{article_a.id}/setujui", params: { digest: digest, feature: "1" }

      expect(response).to redirect_to("/mod/tinjauan")
      expect(flash[:global_notice]).to be_present
      expect(article_a.reload).to have_attributes(published: true, featured: true)
    end

    it "approves without featuring by default" do
      sign_in admin
      post "/mod/tinjauan/#{article_a.id}/setujui", params: { digest: digest }

      expect(article_a.reload).to have_attributes(published: true, featured: false)
    end

    it "refuses an expired digest and keeps the post waiting" do
      sign_in admin
      stale = digest
      article_a.update_columns(title: "Judul diubah penulis")
      post "/mod/tinjauan/#{article_a.id}/setujui", params: { digest: stale }

      expect(response).to redirect_to("/mod/tinjauan/#{article_a.id}")
      expect(flash[:error]).to eq(I18n.t("opini.review.errors.stale"))
      expect(article_a.reload.published).to be(false)
      expect(article_a.opini_review).to be_menunggu_tinjauan
    end

    it "asks for revision with reasons and a note" do
      sign_in mod_a
      post "/mod/tinjauan/#{article_a.id}/revisi",
           params: { digest: digest, reason_codes: %w[sumber_kurang keterbacaan], note: opini_valid_note,
                     internal_note: "intern" }

      expect(response).to redirect_to("/mod/tinjauan")
      review = article_a.reload.opini_review
      expect(review).to be_perlu_revisi
      expect(article_a.opini_review_events.order(:id).last)
        .to have_attributes(reason_codes: %w[sumber_kurang keterbacaan], internal_note: "intern")
    end

    it "re-renders the form with an error when the note is too short" do
      sign_in admin
      post "/mod/tinjauan/#{article_a.id}/revisi", params: { digest: digest, reason_codes: %w[lainnya], note: "pendek" }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include(I18n.t("opini.review.errors.note_too_short", min: Opini::Review::MIN_NOTE))
      expect(article_a.reload.opini_review).to be_menunggu_tinjauan
    end

    it "requires at least one reason" do
      sign_in admin
      post "/mod/tinjauan/#{article_a.id}/tolak", params: { digest: digest, note: opini_valid_note }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(article_a.reload.opini_review).to be_menunggu_tinjauan
    end

    it "rejects with reasons and a note" do
      sign_in admin
      post "/mod/tinjauan/#{article_a.id}/tolak",
           params: { digest: digest, reason_codes: %w[pelanggaran_pedoman], note: opini_valid_note }

      expect(response).to redirect_to("/mod/tinjauan")
      expect(article_a.reload.opini_review).to be_ditolak
    end

    it "404s for a moderator of another channel and for an ordinary user" do
      [mod_b, create(:user)].each do |user|
        sign_in user
        expect_404(:post, "/mod/tinjauan/#{article_a.id}/setujui", params: { digest: digest })
      end
      expect(article_a.reload.published).to be(false)
    end

    it "does not let the author approve their own post" do
      sign_in author

      expect_404(:post, "/mod/tinjauan/#{article_a.id}/setujui", params: { digest: digest })
      expect(article_a.reload.published).to be(false)
    end
  end

  describe "POST /mod/tinjauan/:id/tarik" do
    it "lets the author withdraw a waiting submission (HTML redirect)" do
      sign_in author
      post "/mod/tinjauan/#{article_a.id}/tarik"

      expect(response).to have_http_status(:found)
      expect(Opini::ArticleReview.find_by(article_id: article_a.id)).to be_nil
    end

    it "answers JSON for the editor" do
      sign_in author
      post "/mod/tinjauan/#{article_a.id}/tarik", as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("ok" => true)
    end

    it "404s for anyone but the author, including reviewers" do
      sign_in admin

      expect_404(:post, "/mod/tinjauan/#{article_a.id}/tarik")
      expect(article_a.reload.opini_review).to be_menunggu_tinjauan
    end

    it "reports a post that is no longer waiting" do
      Opini::Review::Reject.call(admin, article_a, reason_codes: %w[lainnya], note: opini_valid_note)
      sign_in author
      post "/mod/tinjauan/#{article_a.id}/tarik", as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body["error"]).to eq(I18n.t("opini.review.errors.not_pending"))
    end

    it "404s when the flag is off" do
      opini_remove_review_flag!
      sign_in author

      expect_404(:post, "/mod/tinjauan/#{article_a.id}/tarik")
    end
  end

  describe "trusting authors" do
    it "lets an admin grant and revoke the graduated status" do
      sign_in admin
      post "/mod/tinjauan/penulis/#{author.id}/percaya"
      expect(Opini::Review::Trust.trusted?(author)).to be(true)

      post "/mod/tinjauan/penulis/#{author.id}/cabut"
      expect(Opini::Review::Trust.trusted?(author)).to be(false)
      expect(response).to have_http_status(:found)
    end

    it "lets a super moderator do it too" do
      sign_in super_mod
      post "/mod/tinjauan/penulis/#{author.id}/percaya"

      expect(Opini::Review::Trust.trusted?(author)).to be(true)
    end

    it "404s for channel moderators and ordinary users" do
      [mod_a, create(:user, :trusted), author].each do |user|
        sign_in user
        expect_404(:post, "/mod/tinjauan/penulis/#{author.id}/percaya")
      end
      expect(Opini::Review::Trust.trusted?(author)).to be(false)
    end

    it "does not let staff trust a blocked account" do
      blocked = create(:user, :suspended)
      sign_in admin

      expect_404(:post, "/mod/tinjauan/penulis/#{blocked.id}/percaya")
      expect(Opini::Review::Trust.trusted?(blocked)).to be(false)
    end
  end

  describe "link on the /mod page" do
    it "shows the queue link with the waiting count to reviewers when the flag is on" do
      sign_in admin
      get "/mod"

      expect(response.body).to include('href="/mod/tinjauan"')
      expect(Nokogiri::HTML(response.body).at_css("a[href='/mod/tinjauan']").text).to include("2")
    end

    it "hides the link for a trusted non-reviewer and when the flag is off" do
      sign_in create(:user, :trusted)
      get "/mod"
      expect(response.body).not_to include("/mod/tinjauan")

      opini_remove_review_flag!
      sign_in admin
      get "/mod"
      expect(response.body).not_to include("/mod/tinjauan")
    end
  end
end
