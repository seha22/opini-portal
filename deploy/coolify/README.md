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

## Pindah ke Cloudflare R2

Isi env berikut lalu redeploy (tanpa perubahan kode; `config/initializers/carrierwave.rb`
sudah mendukung endpoint S3 kustom):

| Env | Nilai |
| --- | --- |
| `AWS_ID` | R2 Access Key ID |
| `AWS_SECRET` | R2 Secret Access Key |
| `AWS_BUCKET_NAME` | nama bucket |
| `AWS_UPLOAD_REGION` | `auto` |
| `AWS_ENDPOINT` | `https://<ACCOUNT_ID>.r2.cloudflarestorage.com` |
| `AWS_PATH_STYLE` | `true` |
| `CARRIERWAVE_ASSET_HOST` | URL publik bucket (`https://pub-xxxx.r2.dev` atau domain kustom R2) |

Gambar yang sudah diunggah ke disk lokal sebelum pindah tidak ikut pindah otomatis.
