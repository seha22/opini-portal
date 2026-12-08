# Fork Opini Portal (F9): reaksi bermakna berbahasa Indonesia + widget "Nilai Tertinggi".
# Flag :opini_reactions mati secara bawaan; `opini:setup` tidak menyalakannya, hanya melaporkan statusnya.
namespace :opini do
  namespace :reactions do
    desc "Nyalakan label reaksi Indonesia dan widget Nilai Tertinggi (flag opini_reactions)"
    task enable: :environment do
      FeatureFlag.enable(Opini::Reactions::FLAG)
      Opini::Reactions.refresh_caches!
      puts "[opini:reactions] flag #{Opini::Reactions::FLAG} nyala"
    end

    desc "Matikan label reaksi Indonesia dan widget (flag opini_reactions); data reaksi tidak berubah"
    task disable: :environment do
      FeatureFlag.disable(Opini::Reactions::FLAG)
      Opini::Reactions.refresh_caches!
      puts "[opini:reactions] flag #{Opini::Reactions::FLAG} mati"
    end

    desc "Status flag dan pemetaan label"
    task status: :environment do
      Opini::Reactions.status_lines.each { |line| puts "[opini:reactions] #{line}" }
    end
  end
end
