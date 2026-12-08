# Fork Opini Portal (F11): lencana "Penulis Terpercaya" tanpa unggah identitas.
# Flag :opini_badges mati secara bawaan; `opini:setup` tidak menyalakannya, hanya melaporkan statusnya.
# Pemberian manual (award); `candidates` hanya menampilkan, tidak memberi.
# rubocop:disable Metrics/BlockLength
namespace :opini do
  namespace :badges do
    desc "Nyalakan tampilan lencana (flag opini_badges), buat lencana bila belum ada, siapkan halaman kriteria (DRAFT)"
    task enable: :environment do
      Opini::WriterBadge.setup!
      Opini::Setup.ensure_badges_page($stdout)
      FeatureFlag.enable(Opini::WriterBadge::FLAG)
      Opini::WriterBadge.refresh_caches!
      puts "[opini:badges] flag #{Opini::WriterBadge::FLAG} nyala"
    end

    desc "Matikan tampilan lencana (flag opini_badges); data lencana tetap ada"
    task disable: :environment do
      FeatureFlag.disable(Opini::WriterBadge::FLAG)
      Opini::WriterBadge.refresh_caches!
      puts "[opini:badges] flag #{Opini::WriterBadge::FLAG} mati"
    end

    desc "Status flag dan lencana"
    task status: :environment do
      Opini::WriterBadge.status_lines.each { |line| puts "[opini:badges] #{line}" }
    end

    desc "Siapkan lencana Penulis Terpercaya dan halaman kriteria (DRAFT)"
    task setup: :environment do
      badge, created = Opini::WriterBadge.setup!
      puts "[opini:badges] lencana #{badge.slug} #{created ? 'dibuat' : 'sudah ada; tidak diubah'}"
      Opini::Setup.ensure_badges_page($stdout)
    end

    desc "Tampilkan kandidat yang memenuhi kriteria minimum (tidak memberi lencana)"
    task candidates: :environment do
      found = Opini::WriterBadge.candidates
      puts "[opini:badges] kandidat: #{found.size}"
      found.each { |user| puts "[opini:badges]   @#{user.username} (#{user.name})" }
    end

    desc "Beri lencana: opini:badges:award[username] (manual, idempoten)"
    task :award, %i[username] => :environment do |_task, args|
      user = User.find_by(username: args[:username].to_s.delete_prefix("@"))
      result = Opini::WriterBadge.award!(user)
      puts "[opini:badges] #{result.message}"
      abort unless result.success? || result.code == :already_awarded
    end

    desc "Cabut lencana: opini:badges:revoke[username,alasan] (alasan dicatat di log)"
    task :revoke, %i[username reason] => :environment do |_task, args|
      user = User.find_by(username: args[:username].to_s.delete_prefix("@"))
      result = Opini::WriterBadge.revoke!(user, reason: args[:reason])
      puts "[opini:badges] #{result.message}"
      abort unless result.success? || result.code == :not_awarded
    end
  end
end
# rubocop:enable Metrics/BlockLength
