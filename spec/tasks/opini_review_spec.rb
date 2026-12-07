require "rails_helper"

# Fork Opini Portal (F7a): task operasional antrean tinjauan.
RSpec.describe "Opini review tasks", type: :task do
  def run(name, *args)
    task = Rake::Task["opini:review:#{name}"]
    task.reenable
    task.invoke(*args)
  end

  before { opini_create_channels! }

  after { opini_remove_review_flag! }

  def trusted?(user)
    Opini::Review.role_names(user).include?("opini_trusted_writer")
  end

  it "enables and disables the flag" do
    expect { run(:enable) }.to output(/opini_review.*nyala/).to_stdout
    expect(FeatureFlag.enabled?(Opini::Review::FLAG)).to be(true)

    expect { run(:disable) }.to output(/opini_review.*mati/).to_stdout
    expect(FeatureFlag.enabled?(Opini::Review::FLAG)).to be(false)
  end

  it "prints the flag, queue counts per state and graduated writers" do
    opini_enable_review!
    author = create(:user)
    opini_submitted_article(author)
    create(:user).add_role(Opini::Review::TRUST_ROLE)

    expect { run(:status) }.to output(/flag opini_review: nyala.*menunggu_tinjauan: 1.*perlu_revisi: 0.*lulus: 1/m)
      .to_stdout
  end

  it "grandfathers authors with at least N published posts (default 1)" do
    veteran = create(:user)
    create(:article, user: veteran, published: true)

    expect { run(:grandfather) }.to output(/1 penulis/).to_stdout
    expect(trusted?(veteran)).to be(true)
  end

  it "accepts a custom minimum for grandfather" do
    veteran = create(:user)
    create(:article, user: veteran, published: true)

    expect { run(:grandfather, "2") }.to output(/0 penulis/).to_stdout
    expect(trusted?(veteran)).to be(false)
  end

  it "grants and revokes trust by username" do
    writer = create(:user)

    expect { run(:trust, writer.username) }.to output(/diberi/).to_stdout
    expect(trusted?(writer)).to be(true)

    expect { run(:untrust, writer.username) }.to output(/dicabut/).to_stdout
    expect(trusted?(writer)).to be(false)
  end

  it "aborts for an unknown username" do
    expect { run(:trust, "tidak-ada") }.to raise_error(SystemExit).and output(/tidak ditemukan/).to_stderr
  end
end
