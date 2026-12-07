require "rails_helper"

RSpec.describe "Status tinjauan pada API artikel milik pengguna" do
  let(:key) { create(:api_secret) }
  let(:headers) { { "api-key" => key.secret, "Accept" => "application/vnd.forem.api-v1+json" } }
  let(:author) { key.user }

  after { opini_remove_review_flag! }

  it "hanya menambahkan status saat flag aktif dan mempertahankan kolom lama" do
    published = create(:article, user: author)
    draft = create(:article, user: author, published: false)
    scheduled = create(:article, user: author, published_at: 2.days.from_now)
    get "/api/articles/me/all", headers: headers
    previous = response.parsed_body
    expect(previous.pluck("id")).to contain_exactly(published.id, draft.id, scheduled.id)
    expect(previous.none? { |record| record.key?("review_status") }).to be(true)

    opini_enable_review!
    get "/api/articles/me/all", headers: headers
    current = response.parsed_body
    expect(current.pluck("id", "review_status")).to contain_exactly(
      [published.id, "terbit"], [draft.id, "draf"], [scheduled.id, "terjadwal"]
    )
    expect(current.map { |record| record.except("review_status") }).to eq(previous)
  end

  it "menyertakan status publikasi dan status ajuan di varian me" do
    published = create(:article, user: author)
    opini_create_channels!
    opini_enable_review!
    waiting = opini_submitted_article(author)

    get "/api/articles/me", headers: headers
    expect(response.parsed_body.pluck("id", "review_status")).to eq([[published.id, "terbit"]])

    get "/api/articles/me/unpublished", headers: headers
    expect(response.parsed_body.pluck("id", "review_status")).to eq([[waiting.id, "menunggu_tinjauan"]])
  end
end
