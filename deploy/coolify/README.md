# Deploy staging Opini Portal di Coolify

- Compose: `docker-compose.coolify-staging.yml` di root repo (root supaya `build.context: .`
  konsisten, karena Coolify menjalankan compose dengan `--project-directory` = root repo).
- Coolify: project `opini-portal`, environment `staging`, aplikasi build pack *Docker Compose*
  dari repo publik `seha22/opini-portal`, branch `staging`.
- Server: VPS Oracle ARM64 (aarch64), 2 vCPU, 12 GB RAM. Image dibangun langsung di server
  (Containerfile target `production`, base `ghcr.io/forem/ruby` multi-arch).
- Service: `web` (puma via `bin/web`, migrasi otomatis lewat `AUTO_PREPARE_DB=true`),
  `sidekiq`, `postgres` (`pgvector/pgvector:pg17`, ekstensi `vector` wajib), `redis` (7-alpine).
- Service tambahan `backup` (backup Postgres harian ke R2, lihat bagian Backup).
- Volume persisten: `opini-uploads` (gambar lokal sementara), `opini-pgdata`, `opini-redis`.

## Env di Coolify

Wajib (rahasia hanya disimpan di Coolify): `SECRET_KEY_BASE`, `POSTGRES_PASSWORD`,
`FOREM_OWNER_SECRET`, `APP_DOMAIN`, `APP_PROTOCOL`.
Tuning: `WEB_CONCURRENCY=2`, `RAILS_MAX_THREADS=5`, `SIDEKIQ_CONCURRENCY=5`.
Branding: `OPINI_COMMUNITY_NAME`.

Setelah deploy pertama: jalankan `bin/rails opini:setup` di container `web`
(scheduled task Coolify "opini-setup", dijalankan manual; idempoten).

## Cloudflare R2 (aktif di staging sejak 6 Des 2026)

`config/initializers/carrierwave.rb` (bawaan fork) sudah mendukung endpoint S3 kustom, jadi
R2 cukup lewat env (tanpa ubah kode storage):

| Env | Nilai staging |
| --- | --- |
| `AWS_ID` | R2 Access Key ID (rahasia, hanya di Coolify) |
| `AWS_SECRET` | R2 Secret Access Key (rahasia, hanya di Coolify) |
| `AWS_BUCKET_NAME` | `opini-portal-staging` |
| `AWS_UPLOAD_REGION` | `auto` |
| `AWS_ENDPOINT` | `https://<ACCOUNT_ID>.r2.cloudflarestorage.com` |
| `AWS_PATH_STYLE` | `true` |
| `CARRIERWAVE_ASSET_HOST` | `https://<APP_DOMAIN>/storage` (proxy app, lihat bawah) |
| `OPINI_STORAGE_PROXY` | `true` |

Bucket R2 bawaannya privat, jadi URL langsung ke `*.r2.cloudflarestorage.com` tidak bisa dibuka
publik. Sementara gambar dilayani lewat proxy baca-saja `GET /storage/uploads/...`
(`app/controllers/opini/storage_proxy_controller.rb`; hanya prefix `uploads/`, cache 1 tahun).

Untuk produksi (disarankan): aktifkan URL publik bucket di dashboard Cloudflare
(R2 > bucket > Settings > Public access: domain kustom, atau `r2.dev` untuk uji coba saja),
lalu set `CARRIERWAVE_ASSET_HOST` ke URL itu dan `OPINI_STORAGE_PROXY=false`. Tidak perlu migrasi
berkas karena key objek sama; tetapi URL gambar yang sudah tertanam di isi artikel lama tetap
menunjuk ke `/storage/...`, jadi biarkan proxy aktif selama masih ada konten lama.

## HTTPS (Let's Encrypt, aktif di staging sejak 7 Des 2026)

Traefik bawaan Coolify menerbitkan sertifikat Let's Encrypt (HTTP-01) untuk domain sslip.io, tanpa DNS.
Syarat: port 80 dan 443 server terbuka dari internet (sudah).

1. Domain service `web` diubah ke `https://opini-staging.168.110.210.173.sslip.io`
   (API: `PATCH /api/v1/applications/<app>` dengan `docker_compose_domains: [{"name":"web","domain":"https://..."}]`).
2. Env Coolify: `APP_PROTOCOL=https://`, `FORCE_SSL_IN_RAILS=true` (cookie sesi `Secure`, HSTS, redirect Rails),
   `CARRIERWAVE_ASSET_HOST=https://<APP_DOMAIN>/storage`. `RAILS_ASSUME_SSL` tetap `false` (Traefik mengirim
   `X-Forwarded-Proto`).
3. Redeploy, lalu jalankan task `opini-setup`.

Catatan:
- Health check internal compose memakai `http://127.0.0.1:3000/up` langsung ke puma. Rails mengecualikan `/up` dari
  redirect SSL dan host authorization (`config/environments/production.rb`), jadi aman.
- http mengalihkan ke https (302 dari Traefik). Sertifikat diperbarui otomatis oleh Traefik (acme.json persisten).
- Uji dari box agen: proxy egress membelokkan `*.sslip.io`, pakai `curl --resolve <host>:443:168.110.210.173 https://<host>/`.
- Rollback ke HTTP: kembalikan domain ke `http://...`, `APP_PROTOCOL=http://`, `FORCE_SSL_IN_RAILS=false`,
  `CARRIERWAVE_ASSET_HOST=http://<APP_DOMAIN>/storage`, redeploy.
- Cookie sesi untuk domain sslip.io memakai `Domain=.sslip.io` (Forem menurunkan domain dari daftar public suffix,
  dan sslip.io tidak ada di daftar itu). Artinya cookie dibagi dengan semua subdomain sslip.io lain. Ini hanya
  masalah staging; domain final (mis. `dikabarinaja.example`) otomatis memakai `.domain-final`.

## Backup Postgres ke R2 (aktif sejak 7 Des 2026)

Service `backup` di compose (`deploy/backup/`: Dockerfile `postgres:17-alpine` + AWS CLI, skrip `backup.sh`).
- Jadwal: `backup.sh loop` tidur sampai 19:00 UTC (= 02:00 WIB) tiap hari (`BACKUP_HOUR_UTC`, `BACKUP_MINUTE_UTC`).
  Setiap run: `pg_dump -Fc` → `pg_restore --list` (validasi) → unggah → `head-object` cocokkan ukuran → hapus
  backup lebih tua dari `BACKUP_RETENTION_DAYS` (bawaan 14).
- Lokasi: `s3://<AWS_BUCKET_NAME>/backups/postgres/forem_production-<UTC timestamp>.dump`
  (override: `BACKUP_BUCKET`, `BACKUP_PREFIX`). Kredensial memakai `AWS_ID`/`AWS_SECRET`/`AWS_ENDPOINT` yang sama dengan app.
- Ukuran dump staging: sekitar 0,6 MB (5 pengguna, 6 artikel).
- Task Coolify nonaktif (eksekusi manual, container `backup`): `backup-run` (satu backup sekarang),
  `backup-list` (daftar objek), `backup-restore-test` (unduh backup terbaru, restore ke DB sementara
  `restore_test_<waktu>`, hitung baris users/articles/comments/tags/pages, hapus DB itu; DB utama tidak disentuh).
  Subperintah lain: `backup.sh prune`.
- PERINGATAN: prefix `backups/` berada di bucket yang sama dengan unggahan gambar. Jangan aktifkan akses publik
  (r2.dev/domain kustom) pada bucket ini tanpa lebih dulu memindahkan backup ke bucket privat terpisah
  (`BACKUP_BUCKET=<bucket-privat>`). Proxy `/storage/*` hanya melayani prefix `uploads/`, jadi aman saat bucket privat.
- Pulihkan produksi/staging dari backup: unduh dump dari R2, hentikan web/sidekiq, `pg_restore --clean --if-exists
  --no-owner -d forem_production <file>` di container postgres, nyalakan kembali.
- Log container `backup` tidak tampil lewat API Coolify; pantau lewat task `backup-list` (harus ada objek berumur <24 jam).

## Opsi URL publik R2 untuk produksi (belum diubah)

- `r2.dev`: cepat, tanpa DNS, tetapi dibatasi laju dan hanya untuk uji coba (kata Cloudflare). URL acak.
- Domain kustom (mis. `media.<domain-final>`): disarankan untuk produksi (cache Cloudflare, tanpa batas r2.dev),
  butuh domain di akun Cloudflare/DNS, jadi menunggu domain final. Setelah aktif: `CARRIERWAVE_ASSET_HOST=https://media...`,
  `OPINI_STORAGE_PROXY=false`; biarkan proxy aktif selama konten lama masih memuat `/storage/...`.
- Pisahkan bucket backup dari bucket publik (lihat peringatan di atas).

## SMTP Brevo (aktif di staging sejak 7 Des 2026)

Penyedia: Brevo SMTP (`smtp-relay.brevo.com:587`, autentikasi `login`). Pengirim terverifikasi
`noreply@elzyna.com` (DKIM+DMARC di `elzyna.com`). Nama tampilan pengirim memakai
`Settings::Community.community_name` (saat ini "DikabarinAja", tanpa spasi), bukan string terpisah.

Env di blok `x-app-env` compose (web dan sidekiq; default kosong): `SMTP_ADDRESS`, `SMTP_PORT`,
`SMTP_AUTHENTICATION`, `SMTP_USER_NAME`, `SMTP_PASSWORD`, `SMTP_DOMAIN`, `DEFAULT_EMAIL`.
Nilai staging hanya di Coolify (password sebagai secret, `is_shown_once`, tidak di repo).

`opini:setup` mengisi `Settings::SMTP` dari ENV hanya bila baris di DB masih kosong, sehingga nilai
kosong di DB tidak menimpa ENV, dan pilihan admin yang sudah terisi tidak diubah. Password tidak
pernah dicetak di log setup. `Settings::General.contact_email` diisi dari `DEFAULT_EMAIL` hanya
bila belum ada di DB.

Dampak: `ForemInstance.smtp_enabled?` menjadi true, `User#confirmation_required?` true, pendaftar
baru diarahkan ke `/confirm-email`. Pengiriman lewat ActiveJob → Sidekiq (adapter dipaksa `:sidekiq`
di `config/environments/production.rb` dan `config/initializers/opini_active_job.rb`, karena railtie
ActiveJob di Forem dinonaktifkan dan bawaan Rails 8 adalah `:async`). Setelan juga bisa dilihat/diubah
di Admin > Settings > SMTP.
