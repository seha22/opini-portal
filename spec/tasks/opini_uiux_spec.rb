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

  it "apply removes the duplicate Hiburan link and links help pages, reporting UX3 steps in dry-run and status" do
    create(:navigation_link, name: "Hiburan & Komunitas", url: "/t/hiburan", section: :default)
    dup = create(:navigation_link, name: "Hiburan & Sport", url: "/t/hiburan", section: :default)
    create(:page, slug: "program-topik", title: "Program Topik", body_markdown: "Isi.", is_top_level_path: true,
                  template: "contained")

    expected = %r{remove_duplicate_hiburan_nav.*link_help_pages: /program-topik akan}m
    expect { run(:apply, "dry_run") }.to output(expected).to_stdout
    expect(NavigationLink.exists?(dup.id)).to be(true)
    expect { run(:status) }.to output(/perlu diterapkan/).to_stdout
    expect { run(:apply) }.to output(/remove_duplicate_hiburan_nav: tautan .* dihapus/).to_stdout
    expect(NavigationLink.exists?(dup.id)).to be(false)
    expect(NavigationLink.exists?(url: "/program-topik")).to be(true)
  end

  it "apply renames the Pedoman heading (UX5): dry-run and status report, apply saves, second run is a no-op" do
    coc = create(:page, slug: "code-of-conduct", title: "Pedoman Komunitas", is_top_level_path: true,
                        template: "contained", body_markdown: "# Pedoman Komunitas & Komentar Situs\n\nIsi.\n")

    expect { run(:apply, "dry_run") }.to output(/rename_pedoman_heading: page code-of-conduct akan diubah/).to_stdout
    expect { run(:status) }.to output(/rename_pedoman_heading: page code-of-conduct perlu diterapkan/).to_stdout
    expect(coc.reload.body_markdown).to start_with("# Pedoman Komunitas & Komentar")
    expect { run(:apply) }.to output(/rename_pedoman_heading: page code-of-conduct heading diganti/).to_stdout
    expect(coc.reload.body_markdown).to eq("# Pedoman Komunitas Situs\n\nIsi.\n")
    expect { run(:apply) }.to output(/rename_pedoman_heading: page code-of-conduct tidak ada perubahan/).to_stdout
  end

  it "apply rewrites http:// own-domain image URLs to https:// (UX6), idempotent, with dry-run and status" do
    allow(ApplicationConfig).to receive(:[]).and_call_original
    allow(ApplicationConfig).to receive(:[]).with("APP_PROTOCOL").and_return("https://")
    Settings::General.app_domain = "portal.example.test"
    article = create(:article, published: true)
    article.update_columns(main_image: "http://portal.example.test/storage/uploads/articles/a.png")

    dry = /https_asset_urls: articles.main_image akan diubah \(1 baris\)/
    done = /https_asset_urls: articles.main_image diperbarui \(1 baris\)/
    expect { run(:apply, "dry_run") }.to output(dry).to_stdout
    expect { run(:status) }.to output(/https_asset_urls: articles.main_image perlu diterapkan/).to_stdout
    expect(article.reload.main_image).to start_with("http://")
    expect { run(:apply) }.to output(done).to_stdout
    expect(article.reload.main_image).to eq("https://portal.example.test/storage/uploads/articles/a.png")
    expect { run(:apply) }.to output(/articles.main_image tidak ada perubahan/).to_stdout
  end

  it "apply saves, and the second run reports no change" do
    expect { run(:apply) }.to output(/1 perubahan diterapkan/).to_stdout
    expect(page.reload.body_markdown).not_to include("DRAFT")
    expect { run(:apply) }.to output(/tidak ada perubahan/).to_stdout
    expect { run(:status) }.to output(/tidak ada perubahan/).to_stdout
  end

  it "adds kind explanations to Kriteria Kurasi once and preserves the existing copy" do
    allow(FeatureFlag).to receive(:enabled?).with(:opini_article_kinds).and_return(true)
    criteria = create(:page, slug: "kriteria-kurasi", title: "Kriteria Kurasi", body_markdown: "Teks redaksi.",
                             template: "contained", is_top_level_path: true)

    expect { run(:apply, "dry_run") }.to output(/explain_article_kinds:.*akan diubah/).to_stdout
    expect { run(:status) }.to output(/explain_article_kinds:.*perlu diterapkan/).to_stdout
    expect(criteria.reload.body_markdown).to eq("Teks redaksi.")
    expect { run(:apply) }.to output(/explain_article_kinds:.*ditambahkan/).to_stdout
    expect(criteria.reload.body_markdown).to start_with("Teks redaksi.")
    expect(criteria.processed_html).to include("Jenis tulisan", "Fakta", "Fiksi")
    expect { run(:apply) }.to output(/explain_article_kinds: tidak ada perubahan/).to_stdout
  end

  it "reports the outdated Program Topik instructions before applying the change" do
    old = "## Cara Ikut Topik Pilihan\n- Buka tombol **Tulis tentang topik ini** di beranda; " \
          "editor akan terisi tag topik."
    topic = create(:page, slug: "program-topik", is_top_level_path: true, template: "contained", body_markdown: old)

    expect { run(:status) }.to output(/update_program_topic_instructions: .*perlu diterapkan/).to_stdout
    expect { run(:apply, "dry_run") }.to output(/update_program_topic_instructions: .*akan diubah/).to_stdout
    expect(topic.reload.body_markdown).to eq(old)
    expect { run(:apply) }.to output(/update_program_topic_instructions: .*diperbarui/).to_stdout
    expect(topic.reload.body_markdown).to include("tambahkan tag topik di editor")
    expect { run(:apply) }.to output(/update_program_topic_instructions: tidak ada perubahan/).to_stdout
  end
end
