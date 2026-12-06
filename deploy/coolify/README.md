# Deploy staging Opini Portal di Coolify

- Compose: `docker-compose.coolify-staging.yml` di root repo (root supaya `build.context: .`
  konsisten, karena Coolify menjalankan compose dengan `--project-directory` = root repo).
- Coolify: project `opini-portal`, environment `staging`, aplikasi build pack *Docker Compose*
  dari repo publik `seha22/opini-portal`, branch `staging`.
- Server: VPS Oracle ARM64 (aarch64), 2 vCPU, 12 GB RAM. Image dibangun langsung di server
  (Containerfile target `production`, base `ghcr.io/forem/ruby` multi-arch).
- Service: `web` (puma via `bin/web`, migrasi otomatis lewat `AUTO_PREPARE_DB=true`),
  `sidekiq`, `postgres` (`pgvector/pgvector:pg17`, ekstensi `vector` wajib), `redis` (7-alpine).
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
| `CARRIERWAVE_ASSET_HOST` | `http://<APP_DOMAIN>/storage` (proxy app, lihat bawah) |
| `OPINI_STORAGE_PROXY` | `true` |

Bucket R2 bawaannya privat, jadi URL langsung ke `*.r2.cloudflarestorage.com` tidak bisa dibuka
publik. Sementara gambar dilayani lewat proxy baca-saja `GET /storage/uploads/...`
(`app/controllers/opini/storage_proxy_controller.rb`; hanya prefix `uploads/`, cache 1 tahun).

Untuk produksi (disarankan): aktifkan URL publik bucket di dashboard Cloudflare
(R2 > bucket > Settings > Public access: domain kustom, atau `r2.dev` untuk uji coba saja),
lalu set `CARRIERWAVE_ASSET_HOST` ke URL itu dan `OPINI_STORAGE_PROXY=false`. Tidak perlu migrasi
berkas karena key objek sama; tetapi URL gambar yang sudah tertanam di isi artikel lama tetap
menunjuk ke `/storage/...`, jadi biarkan proxy aktif selama masih ada konten lama.
