# Fork Opini Portal (F8): operasi kurasi terlihat (Pilihan, Artikel Utama, Diangkat Kembali).
# Flag :opini_curation mati secara bawaan; `opini:setup` tidak menyalakannya, hanya melaporkan statusnya.
namespace :opini do
  namespace :curation do
    desc "Nyalakan kurasi terlihat (flag opini_curation) dan siapkan halaman Kriteria Kurasi (DRAFT)"
    task enable: :environment do
      FeatureFlag.enable(Opini::Curation::FLAG)
      Opini::Curation.refresh_caches!
      puts "[opini:curation] flag #{Opini::Curation::FLAG} nyala"
      Opini::Setup.ensure_curation_page($stdout)
    end

    desc "Matikan kurasi terlihat (flag opini_curation); data kurasi tetap ada"
    task disable: :environment do
      FeatureFlag.disable(Opini::Curation::FLAG)
      Opini::Curation.refresh_caches!
      puts "[opini:curation] flag #{Opini::Curation::FLAG} mati"
    end

    desc "Status flag, jumlah Artikel Utama aktif dan Diangkat Kembali aktif"
    task status: :environment do
      Opini::Curation.status_lines.each { |line| puts "[opini:curation] #{line}" }
    end
  end
end
