require "rails_helper"

# Fork Opini Portal (UX1): rake opini:uiux:apply dan opini:uiux:status.
RSpec.describe "Opini uiux tasks", type: :task do
  let(:banner) { Opini::UiuxFixes::DRAFT_BANNER }
  let!(:page) do
    create(:page, slug: "about", title: "Tentang", body_markdown: "#{banner}\n\nIsi.\n",
                  is_top_level_path: true, template: "contained")
  end

  def run(name, *args)
    task = Rake::Task["opini:uiux:#{name}"]
    task.reenable
    task.invoke(*args)
  end

  after { ENV.delete("DRY_RUN") }

  it "apply[dry_run] does not save" do
    expect { run(:apply, "dry_run") }.to output(/dry-run.*page about akan diubah/m).to_stdout
    expect(page.reload.body_markdown).to include(banner)
  end

  it "DRY_RUN=1 does not save" do
    ENV["DRY_RUN"] = "1"
    expect { run(:apply) }.to output(/dry-run/).to_stdout
    expect(page.reload.body_markdown).to include(banner)
  end

  it "status reports pending without saving" do
    expect { run(:status) }.to output(/1 perubahan masih perlu diterapkan/).to_stdout
    expect(page.reload.body_markdown).to include(banner)
  end

  it "apply saves, and the second run reports no change" do
    expect { run(:apply) }.to output(/1 perubahan diterapkan/).to_stdout
    expect(page.reload.body_markdown).not_to include("DRAFT")
    expect { run(:apply) }.to output(/tidak ada perubahan/).to_stdout
    expect { run(:status) }.to output(/tidak ada perubahan/).to_stdout
  end
end
