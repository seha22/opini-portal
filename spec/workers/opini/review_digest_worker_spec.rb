require "rails_helper"

RSpec.describe Opini::ReviewDigestWorker do
  let(:admin) { create(:user, :admin) }
  let(:super_moderator) { create(:user, :super_moderator) }
  let(:channel_moderator) { opini_channel_moderator }
  let(:other_moderator) { opini_channel_moderator(Opini::Setup::CHANNELS.second[:slug]) }
  let(:author) { create(:user) }

  before do
    opini_create_channels!
    opini_enable_review!
  end

  after { opini_remove_review_flag! }

  it "terdaftar di jadwal Sidekiq pukul 08.00 WIB" do
    path = Rails.root.join("config/schedule.yml")
    schedule = Sidekiq::Cron::Support.load_yaml(ERB.new(path.read).result)
    configuration = schedule.fetch("opini_review_digest").merge(name: "opini_review_digest",
                                                                fetch_missing_args: false)
    job = Sidekiq::Cron::Job.new(configuration)

    expect(job.klass).to eq(described_class.name)
    expect(Fugit.parse_cronish(job.cron).next_time(Time.utc(2026, 12, 7)).utc).to eq(Time.utc(2026, 12, 7, 1))
  end

  it "mengantrekan ringkasan hanya untuk peninjau beremail terkonfirmasi dengan ajuan dalam cakupannya" do
    admin
    super_moderator
    channel_moderator
    other_moderator
    create(:user, :admin).update_columns(confirmed_at: nil)
    create(:user, :admin).update_columns(email: "")
    create(:user, :admin).add_role(:suspended)
    opini_submitted_article(author)

    action = :ringkasan_harian
    expect { described_class.new.perform }
      .to have_enqueued_mail(Opini::ReviewMailer, action).exactly(3).times
      .and(have_enqueued_mail(Opini::ReviewMailer, action).with(params: { user: admin }, args: []))
      .and(have_enqueued_mail(Opini::ReviewMailer, action).with(params: { user: super_moderator }, args: []))
      .and(have_enqueued_mail(Opini::ReviewMailer, action).with(params: { user: channel_moderator }, args: []))
  end

  it "melewati peninjau yang hanya memiliki laporan, tanpa ajuan menunggu" do
    admin
    article = create(:article, user: author, published: false)
    article.update_columns(published: true, published_at: 1.day.ago)
    create(:vomit_reaction, reactable: article)

    expect { described_class.new.perform }.not_to have_enqueued_mail(Opini::ReviewMailer, :ringkasan_harian)
  end

  it "tidak menjadwalkan surel saat flag mati" do
    admin
    opini_submitted_article(author)
    opini_remove_review_flag!

    expect { described_class.new.perform }.not_to have_enqueued_mail(Opini::ReviewMailer, :ringkasan_harian)
  end
end
