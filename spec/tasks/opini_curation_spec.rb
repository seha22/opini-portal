require "rails_helper"

# Fork Opini Portal (F8): task operasional kurasi terlihat.
RSpec.describe "Opini curation tasks", type: :task do
  def run(name)
    task = Rake::Task["opini:curation:#{name}"]
    task.reenable
    task.invoke
  end

  after do
    FeatureFlag.remove(Opini::Curation::FLAG) if FeatureFlag.exist?(Opini::Curation::FLAG)
    Page.where(slug: Opini::Setup::CURATION_PAGE[:slug]).destroy_all
  end

  it "enables and disables the flag" do
    expect { run(:enable) }.to output(/opini_curation.*nyala/).to_stdout
    expect(FeatureFlag.enabled?(Opini::Curation::FLAG)).to be(true)

    expect { run(:disable) }.to output(/opini_curation.*mati/).to_stdout
    expect(FeatureFlag.enabled?(Opini::Curation::FLAG)).to be(false)
  end

  it "creates the Kriteria Kurasi page as a draft on enable, idempotently and without overwriting admin edits" do
    expect { run(:enable) }.to output(/kriteria-kurasi/).to_stdout
    page = Page.find_by!(slug: "kriteria-kurasi", subforem_id: nil)
    expect(page.body_markdown).to include("Artikel Utama")
    expect(page.body_markdown).not_to include("DRAFT")
    expect { run(:enable) }.to output(/kriteria-kurasi/).to_stdout
    expect(Page.where(slug: "kriteria-kurasi").count).to eq(1)

    page.update_columns(body_markdown: "Teks admin sendiri")
    expect { run(:enable) }.to output(/LEWATI page kriteria-kurasi/).to_stdout
    expect(page.reload.body_markdown).to eq("Teks admin sendiri")
  end

  it "prints the flag and active counts" do
    FeatureFlag.enable(Opini::Curation::FLAG)
    staff = create(:user, :admin)
    Opini::Curation.headline!(staff, create(:article))

    pattern = /flag opini_curation: nyala.*artikel utama aktif: 1 \(maks 5\).*diangkat kembali aktif: 0/m
    expect { run(:status) }.to output(pattern).to_stdout
  end

  it "reports a missing flag without creating it" do
    expect { run(:status) }.to output(/mati \(belum dibuat\)/).to_stdout
    expect(FeatureFlag.exist?(Opini::Curation::FLAG)).to be(false)
  end

  it "is only reported, never enabled, by opini:setup, and creates no curation page while the flag is off" do
    output = StringIO.new
    Opini::Setup.call(io: output)
    expect(output.string).to include("flag opini_curation: mati")
    expect(FeatureFlag.enabled?(Opini::Curation::FLAG)).to be(false)
    expect(Page.exists?(slug: "kriteria-kurasi")).to be(false)
  end
end
