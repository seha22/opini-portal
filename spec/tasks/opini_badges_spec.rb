require "rails_helper"

RSpec.describe "Opini badges tasks", sidekiq: :fake, type: :task do
  let(:flag) { Opini::WriterBadge::FLAG }

  def run(name, *args)
    task = Rake::Task["opini:badges:#{name}"]
    task.reenable
    task.invoke(*args)
  end

  after { FeatureFlag.remove(flag) if FeatureFlag.exist?(flag) }

  it "only reports the absent flag during general setup" do
    io = StringIO.new
    Opini::Setup.call(io: io)

    expect(io.string).to include("flag opini_badges: mati (belum dibuat)")
    expect(FeatureFlag.exist?(flag)).to be(false)
    expect(Badge.exists?(slug: Opini::WriterBadge::SLUG)).to be(false)
  end

  it "creates a badge with an image and a draft criteria page idempotently while the flag stays off" do
    2.times { expect { run(:setup) }.to output(/penulis-terpercaya/).to_stdout }
    badge = Badge.find_by!(slug: Opini::WriterBadge::SLUG)
    expect(badge.badge_image).to be_present
    page = Page.where(slug: "lencana-penulis-terpercaya", subforem_id: nil).sole
    expect(page.body_markdown).to include("DRAFT", "60 hari", "KTP", "Pencabutan")
    expect(FeatureFlag.exist?(flag)).to be(false)
  end

  it "enables, reports and disables the flag" do
    expect { run(:enable) }.to output(/opini_badges.*nyala/).to_stdout
    expect(FeatureFlag.enabled?(flag)).to be(true)
    expect { run(:status) }.to output(/nyala.*pemegang: 0/m).to_stdout
    expect { run(:disable) }.to output(/opini_badges.*mati/).to_stdout
    expect(FeatureFlag.enabled?(flag)).to be(false)
  end

  it "awards and revokes manually, safely repeating both operations" do
    author = create(:user)
    author.notification_setting.update!(email_badge_notifications: false)
    badge = create(:badge, slug: Opini::WriterBadge::SLUG)

    2.times { expect { run(:award, author.username) }.to output(/#{author.username}/).to_stdout }
    expect(badge.badge_achievements.count).to eq(1)
    allow(Rails.logger).to receive(:info).and_call_original
    2.times do
      expect { run(:revoke, author.username, "Pelanggaran pedoman") }.to output(/#{author.username}/).to_stdout
    end
    expect(Rails.logger).to have_received(:info).with(/revoke user=#{author.id} reason="Pelanggaran pedoman"/).once
    expect(badge.badge_achievements).to be_empty
  end

  it "prints a candidate list without awarding anything" do
    expect { run(:candidates) }.to output(/kandidat: 0/).to_stdout
    expect(BadgeAchievement.count).to eq(0)
  end
end
