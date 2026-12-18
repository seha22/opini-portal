require "rails_helper"

RSpec.describe "Opini response notifications" do
  let(:recipient) { create(:user) }
  let(:writer) { create(:user) }
  let(:origin) { create(:published_article, user: recipient, opini_kind: "opini") }
  let(:action) { "OpiniResponse" }

  before do
    FeatureFlag.enable(:opini_article_kinds)
    allow(Settings::UserExperience).to receive(:default_locale).and_return("id")
  end

  after do
    %i[opini_article_kinds opini_review].each { |flag| FeatureFlag.remove(flag) if FeatureFlag.exist?(flag) }
  end

  def write_response(published:)
    post "/articles", params: {
      article: {
        title: "Tanggapan Ruang Warga",
        bodyMarkdown: "Ruang bersama perlu dirawat bersama.",
        opiniKind: "opini",
        opiniRespondsToId: origin.id,
        published: published
      }
    }, as: :json
    expect(response).to have_http_status(:ok)
    Article.find(response.parsed_body.fetch("id"))
  end

  def response_notifications
    Notification.where(action: action)
  end

  it "notifies only the pemantik author when the draft first publishes and links to the response" do
    sign_in writer
    reply = write_response(published: false)
    expect(response_notifications).to be_empty

    expect do
      put "/articles/#{reply.id}", params: { article: { published: true } }, as: :json
    end.to change(response_notifications, :count).by(1)

    notification = response_notifications.sole
    expect(notification).to have_attributes(user_id: recipient.id, notifiable_id: reply.id, read: false)

    get "/notifications"
    expect(response.body).not_to include("Tanggapan Ruang Warga")

    sign_out writer
    sign_in recipient
    get "/notifications/posts"
    row = Nokogiri::HTML(response.body).at_css("[data-notification-id='#{notification.id}']")
    expect(row.text).to include("menanggapi tulisan Anda")
    expect(row.at_css("a[href='#{reply.reload.path}']").text).to eq("Tanggapan Ruang Warga")
  end

  it "notifies the author only after editorial approval" do
    origin
    recipient.add_role(:admin)
    FeatureFlag.enable(:opini_review)
    sign_in writer

    reply = write_response(published: true)
    expect(reply.opini_review).to be_menunggu_tinjauan
    expect(response_notifications).to be_empty

    result = Opini::Review::Approve.call(recipient, reply, digest: Opini::Review.digest(reply))
    expect(result).to be_success
    expect(response_notifications.sole).to have_attributes(user_id: recipient.id, notifiable_id: reply.id)
  end

  it "does not notify again after edits and does not revive an expired notification on republish" do
    sign_in writer
    reply = write_response(published: true)
    notification = response_notifications.sole
    notification.update!(read: true)

    put "/articles/#{reply.id}", params: { article: { title: "Tanggapan disunting", published: true } }, as: :json
    expect(response_notifications.sole).to eq(notification)
    expect(notification.reload).to be_read

    notification.destroy!
    put "/articles/#{reply.id}", params: { article: { published: false } }, as: :json
    put "/articles/#{reply.id}", params: { article: { published: true } }, as: :json
    expect(response_notifications).to be_empty
  end

  it "waits for the current scheduled publication and tolerates retries" do
    scheduled_at = 1.hour.from_now.change(usec: 0)
    reply = create(:published_article, user: writer, opini_kind: "opini", opini_responds_to_id: origin.id,
                                       published_at: scheduled_at)
    stamp = scheduled_at.utc.iso8601(6)
    worker = Opini::ResponseNotifyWorker.new
    expect(Opini::ResponseNotifyWorker.jobs.pluck("args")).to include([reply.id, stamp])
    expect { worker.perform(reply.id, stamp) }.not_to change(response_notifications, :count)

    Timecop.travel(scheduled_at + 1.second) do
      expect { worker.perform(reply.id, stamp) }.to change(response_notifications, :count).by(1)
      response_notifications.sole.destroy!
      expect { worker.perform(reply.id, stamp) }.not_to change(response_notifications, :count)
    end
  end

  it "notifies at first publication after an earlier schedule was canceled" do
    scheduled_at = 1.hour.from_now.change(usec: 0)
    reply = create(:published_article, user: writer, opini_kind: "opini", opini_responds_to_id: origin.id,
                                       published_at: scheduled_at)
    Articles::Unpublish.call(writer, reply)
    sign_in writer

    Timecop.travel(scheduled_at + 1.second) do
      put "/articles/#{reply.id}", params: { article: { published: true } }, as: :json
      expect(response).to have_http_status(:ok)
      expect(response_notifications.sole).to have_attributes(user_id: recipient.id, notifiable_id: reply.id)
    end
  end

  it "re-enrolls a future response that was scheduled before notifications were enabled" do
    source = origin
    FeatureFlag.disable(:opini_article_kinds)
    scheduled_at = 1.hour.from_now.change(usec: 0)
    reply = create(:published_article, user: writer, opini_kind: "opini", opini_responds_to_id: source.id,
                                       published_at: scheduled_at)
    FeatureFlag.enable(:opini_article_kinds)
    expect(Opini::ResponseNotifier.schedule_pending).to eq(1)
    expect(Opini::ResponseNotifyWorker.jobs.pluck("args")).to include([reply.id, scheduled_at.utc.iso8601(6)])
    expect(response_notifications).to be_empty
  end

  it "does not notify authors of their own responses" do
    sign_in recipient
    expect { write_response(published: true) }.not_to change(response_notifications, :count)
  end
end
