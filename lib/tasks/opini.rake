namespace :opini do
  desc "Terapkan konfigurasi F1 Opini Portal (branding, kanal, navigasi, halaman); idempoten"
  task setup: :environment do
    Opini::Setup.call
  end

  desc "Beri/cabut peran tag moderator satu pengguna pada satu kanal: opini:moderators[username,kanal(,hapus)]"
  task :moderators, %i[username channel action] => :environment do |_task, args|
    ok = Opini::Moderators.call(username: args[:username], channel: args[:channel], action: args[:action])
    abort unless ok
  end
end
