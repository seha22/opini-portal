require "rails_helper"

# Fork Opini Portal (F10): task operasional Topik Pilihan & Kegiatan.
RSpec.describe "Opini programs tasks", type: :task do
  def run(name, *args)
    task = Rake::Task["opini:programs:#{name}"]
    task.reenable
    task.invoke(*args)
  end

  after do
    Settings::Campaign.clear_cache # rollback transaksi tidak membersihkan cache Settings
    FeatureFlag.remove(Opini::Programs::FLAG) if FeatureFlag.exist?(Opini::Programs::FLAG)
    Page.where(slug: Opini::Setup::PROGRAMS_PAGE[:slug]).destroy_all
  end

  it "enables and disables the flag" do
    expect { run(:enable) }.to output(/opini_programs.*nyala/).to_stdout
    expect(FeatureFlag.enabled?(Opini::Programs::FLAG)).to be(true)

    expect { run(:disable) }.to output(/opini_programs.*mati/).to_stdout
    expect(FeatureFlag.enabled?(Opini::Programs::FLAG)).to be(false)
  end

  it "creates the help page as a draft on enable, idempotently and without overwriting admin edits" do
    expect { run(:enable) }.to output(/program-topik/).to_stdout
    page = Page.find_by!(slug: "program-topik", subforem_id: nil)
    expect(page.body_markdown).to include("Topik Pilihan")
    expect(page.body_markdown).not_to include("DRAFT")
    expect { run(:enable) }.to output(/program-topik/).to_stdout
    expect(Page.where(slug: "program-topik").count).to eq(1)

    page.update_columns(body_markdown: "Teks admin")
    expect { run(:enable) }.to output(/LEWATI/).to_stdout
    expect(page.reload.body_markdown).to eq("Teks admin")
  end

  it "sets the topic idempotently and turns it off" do
    2.times { expect { run(:topic, "lingkungan", "Banjir Kota", "Ceritakan", "3") }.to output(/lingkungan/).to_stdout }
    expect(Tag.where(name: "lingkungan").count).to eq(1)
    expect(Settings::Campaign.featured_tags).to eq(["lingkungan"])
    expect(Settings::Campaign.display_name).to eq("Banjir Kota")
    expect(Settings::Campaign.articles_expiry_time).to eq(3)
    expect(Settings::Campaign.sidebar_enabled).to be(true)

    expect { run(:topic_off) }.to output(/dimatikan/).to_stdout
    expect(Settings::Campaign.sidebar_enabled).to be(false)
  end

  it "aborts without a tag" do
    expect { run(:topic) }.to raise_error(SystemExit).and output(/GAGAL/).to_stderr
  end

  it "prints the status" do
    expect { run(:status) }.to output(/flag opini_programs: mati.*topik:.*kegiatan:/m).to_stdout
  end

  it "is only reported, never enabled, by opini:setup" do
    io = StringIO.new
    Opini::Setup.call(io: io)
    expect(io.string).to include("flag opini_programs: mati")
    expect(FeatureFlag.exist?(Opini::Programs::FLAG)).to be(false)
  end
end
