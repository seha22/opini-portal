namespace :opini do
  namespace :kinds do
    desc "Nyalakan jenis tulisan, sumber, dan tanggapan"
    task enable: :environment do
      FeatureFlag.enable(Opini::ArticleKinds::FLAG)
      Opini::ArticleKinds.purge_edges
      puts "[opini:kinds] #{Opini::ArticleKinds.flag_line}"
    end

    desc "Matikan jenis tulisan, sumber, dan tanggapan"
    task disable: :environment do
      FeatureFlag.disable(Opini::ArticleKinds::FLAG)
      Opini::ArticleKinds.purge_edges
      puts "[opini:kinds] #{Opini::ArticleKinds.flag_line}"
    end

    desc "Antrekan notifikasi Tanggapan untuk tulisan yang sudah dijadwalkan sebelum deploy"
    task schedule_response_notifications: :environment do
      count = Opini::ResponseNotifier.schedule_pending
      puts "[opini:kinds] #{count} tanggapan terjadwal diperiksa"
    end

    desc "Tampilkan status fitur jenis tulisan"
    task status: :environment do
      puts "[opini:kinds] #{Opini::ArticleKinds.flag_line}"
    end
  end
end
