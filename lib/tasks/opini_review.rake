# Fork Opini Portal (F7a): operasi antrean tinjauan pra-terbit (docs/opini-f7-plan.md, docs/HANDOFF.md F7a).
# Flag :opini_review mati secara bawaan; `opini:setup` tidak menyalakannya.
namespace :opini do # rubocop:disable Metrics/BlockLength
  namespace :review do # rubocop:disable Metrics/BlockLength
    desc "Nyalakan antrean tinjauan (flag opini_review)"
    task enable: :environment do
      FeatureFlag.enable(Opini::Review::FLAG)
      puts "[opini:review] flag #{Opini::Review::FLAG} nyala"
      if ENV[Opini::Review::ENV_SWITCH] == "false"
        puts "[opini:review] PERINGATAN: #{Opini::Review::ENV_SWITCH}=false, gerbang tetap tidak aktif"
      end
    end

    desc "Matikan antrean tinjauan (flag opini_review); data review tetap ada"
    task disable: :environment do
      FeatureFlag.disable(Opini::Review::FLAG)
      puts "[opini:review] flag #{Opini::Review::FLAG} mati"
    end

    desc "Antrekan satu ringkasan harian untuk peninjau yang memiliki ajuan menunggu"
    task digest: :environment do
      Opini::ReviewDigestWorker.new.perform
    end

    desc "Status flag, jumlah antrean per state, dan jumlah penulis lulus"
    task status: :environment do
      Opini::Review::Status.lines.each { |line| puts "[opini:review] #{line}" }
    end

    desc "Beri status lulus ke penulis dengan >= N artikel terbit: opini:review:grandfather[N] (bawaan 1)"
    task :grandfather, %i[min] => :environment do |_task, args|
      min = (args[:min].presence || 1).to_i
      count = Opini::Review::Trust.grandfather!(min_published: min)
      puts "[opini:review] #{count} penulis diberi status lulus (minimal #{min} artikel terbit)"
    end

    desc "Beri status lulus ke satu penulis: opini:review:trust[username]"
    task :trust, %i[username] => :environment do |_task, args|
      user = User.find_by(username: args[:username].to_s)
      abort "[opini:review] pengguna '#{args[:username]}' tidak ditemukan" unless user

      changed = Opini::Review::Trust.grant!(user, actor: nil)
      puts "[opini:review] #{user.username} #{changed ? 'diberi status lulus' : 'sudah lulus; tidak diubah'}"
    end

    desc "Cabut status lulus satu penulis: opini:review:untrust[username]"
    task :untrust, %i[username] => :environment do |_task, args|
      user = User.find_by(username: args[:username].to_s)
      abort "[opini:review] pengguna '#{args[:username]}' tidak ditemukan" unless user

      changed = Opini::Review::Trust.revoke!(user, actor: nil)
      puts "[opini:review] #{user.username} #{changed ? 'status lulus dicabut' : 'tidak berstatus lulus; tidak diubah'}"
    end
  end
end
