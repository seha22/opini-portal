# Fork Opini Portal (F10): Topik Pilihan (Settings::Campaign) dan widget Kegiatan.
# Flag :opini_programs mati secara bawaan; `opini:setup` tidak menyalakannya, hanya melaporkan statusnya.
namespace :opini do
  namespace :programs do
    desc "Nyalakan Topik Pilihan dan widget Kegiatan (flag opini_programs) dan siapkan halaman bantuan (DRAFT)"
    task enable: :environment do
      FeatureFlag.enable(Opini::Programs::FLAG)
      Opini::Programs.refresh_caches!
      puts "[opini:programs] flag #{Opini::Programs::FLAG} nyala"
      Opini::Setup.ensure_programs_page($stdout)
    end

    desc "Matikan Topik Pilihan dan widget Kegiatan (flag opini_programs); pengaturan Campaign tidak diubah"
    task disable: :environment do
      FeatureFlag.disable(Opini::Programs::FLAG)
      Opini::Programs.refresh_caches!
      puts "[opini:programs] flag #{Opini::Programs::FLAG} mati"
    end

    desc "Status flag, topik aktif, dan jumlah event mendatang"
    task status: :environment do
      Opini::Programs.status_lines.each { |line| puts "[opini:programs] #{line}" }
    end
  end
end

# Pengaturan topik (Settings::Campaign) bekerja walau flag mati; flag hanya mengatur tampilan di beranda/editor.
namespace :opini do
  namespace :programs do
    desc "Setel topik aktif: opini:programs:topic[tag,judul,ajakan,minggu] (idempoten; tag dibuat bila belum ada)"
    task :topic, %i[tag title call_to_action weeks] => :environment do |_task, args|
      topic = Opini::Programs.set_topic!(tag_name: args[:tag], title: args[:title],
                                         call_to_action: args[:call_to_action], weeks: args[:weeks])
      puts "[opini:programs] topik: \"#{topic.title}\" tag=#{topic.tag} aktif"
    rescue ArgumentError => e
      abort "[opini:programs] GAGAL: #{e.message}"
    end

    desc "Matikan topik aktif (Settings::Campaign.sidebar_enabled = false)"
    task topic_off: :environment do
      Opini::Programs.topic_off!
      puts "[opini:programs] topik dimatikan"
    end
  end
end
