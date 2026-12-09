# Fork Opini Portal (UX1+): perbaikan konten hasil audit UI/UX yang menyentuh isi database.
# Urutan deploy: deploy kode, lalu `opini:uiux:apply[dry_run]`, lalu `opini:uiux:apply`.
namespace :opini do
  namespace :uiux do
    desc "Terapkan perbaikan konten UI/UX (idempoten). Dry-run: opini:uiux:apply[dry_run] atau DRY_RUN=1"
    task :apply, [:mode] => :environment do |_task, args|
      dry_run = args[:mode].to_s == "dry_run" || ENV["DRY_RUN"].to_s.match?(/\A(1|true)\z/i)
      Opini::UiuxFixes.call(dry_run: dry_run, io: $stdout)
    end

    desc "Laporkan perbaikan konten UI/UX yang masih perlu diterapkan (tidak menyimpan apa pun)"
    task status: :environment do
      Opini::UiuxFixes.status(io: $stdout)
    end
  end
end
