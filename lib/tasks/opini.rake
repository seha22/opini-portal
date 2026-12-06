namespace :opini do
  desc "Terapkan konfigurasi F1 Opini Portal (branding, kanal, navigasi, halaman); idempoten"
  task setup: :environment do
    Opini::Setup.call
  end
end
