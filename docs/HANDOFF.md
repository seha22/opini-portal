# HANDOFF — Opini Portal

Terakhir diperbarui: 6 Des 2026 (WIB), akhir F0.

## Status
- **F0 selesai**: fork `seha22/opini-portal` (upstream `forem/forem`), branch `staging`, dev env jalan, smoke test lulus.
- F1–F7 belum dimulai (lihat `docs/rencana.md`).

## Lingkungan dev (box Linux Debian 13, user non-root dengan sudo)
| Komponen | Versi | Catatan |
| :--- | :--- | :--- |
| Ruby | 3.3.14 | via mise (biner prakompilasi), sesuai `.ruby-version` |
| Node | 22.23.4 | via mise, sesuai `.nvmrc` |
| Yarn | 4.1.0 | via corepack/`package.json` |
| PostgreSQL | 17.12 | apt; `postgresql-17-pgvector` 0.8.0; `pg_hba` lokal 127.0.0.1/::1 = trust (hanya dev); role superuser `box` |
| Redis | 8.0.2 | apt, `localhost:6379` |
- Path lokal: `/workspace/opini-portal`. Toolchain: `. /workspace/opini-env.sh`.
- Layanan tidak dikelola systemd (kontainer): `sudo pg_ctlcluster 17 main start && sudo service redis-server start`.
- DB dev `Forem_development` (di-seed, 15 user contoh); DB test `Forem_test` (schema dimuat).
- Server dev: `bin/rails s -p 3000 -b 0.0.0.0` (HTTP 200 di `http://localhost:3000/`; log `/tmp/opini-server.log`). Jika box di-restart, jalankan ulang layanan + server.
- Aset JS: `yarn build` (output `app/assets/builds`, gitignored).
- Smoke test: `bundle exec rspec spec/models/tag_spec.rb spec/models/badge_spec.rb` → 66 contoh, 0 gagal.

## Keputusan
1. Nama sementara **"Opini Portal"**; branding wajib via konfigurasi (Settings admin/ENV), bukan hardcode. Staging pakai domain bawaan Coolify/sslip.io.
2. Moderasi: bawaan Forem dulu untuk beta undangan. Antrean tinjauan pra-terbit + status "Perlu Revisi" → **F7** (setelah staging live).
3. Object storage: **Cloudflare R2** (S3-compatible); kredensial via ENV/Coolify, tidak boleh ada di repo.
4. Branch: kerja di `staging`; `main` hanya via PR (`main` belum pernah di-push dari sini).
5. Toolchain Ruby/Node lewat mise; PostgreSQL/Redis lewat apt (tanpa Docker; Docker tidak tersedia di box).

## Perubahan pada kode inti Forem
Belum ada. Perubahan F0 hanya dokumentasi: `AGENTS.md` (digabung dengan aturan upstream, isi Forem dipertahankan), `CLAUDE.md` (symlink ke `AGENTS.md`, sebelumnya berisi `@AGENTS.md`), `docs/spesifikasi-modifikasi.md`, `docs/rencana.md`, `docs/HANDOFF.md`.

## Catatan & jebakan
- `bin/setup` menjalankan `bundle config cache_all true` + `bundle install` sehingga mengubah `vendor/cache`; perubahan itu sudah dibatalkan (`git checkout -- vendor/cache`). Jangan commit.
- `bin/setup` pertama gagal di `db:prepare` karena Postgres meminta password via `::1`; diatasi dengan mengizinkan `trust` untuk koneksi loopback (dev saja).
- Aturan upstream meminta perubahan instruksi AI direplikasi ke `.cursorrules`, `.windsurfrules`, `.github/copilot-instructions.md`. Bagian "Proyek Opini Portal" di `AGENTS.md` bersifat khusus fork dan belum direplikasi ke berkas itu; putuskan bila alat lain dipakai.
- Peringatan `[DEPRECATION] Template.register_tag` (Liquid) dari upstream, abaikan.
- Sumber daya box saat setup: RAM 15 GiB total (~11 GiB tersedia), disk `/workspace` 125 GB (61 GB bebas), 8 vCPU.

## Langkah berikutnya
1. Review/merge ini ke `main` lewat PR bila diperlukan (staging → main).
2. Mulai **F1** (fondasi konfigurasi) saat user memberi aba-aba: cek `config/locales` untuk `id`, siapkan skrip/seed idempoten untuk 9 kanal tag terkurasi, navigation links, Pages tata kelola, batas 4 tag.
3. Hal menunggu user: nama final/domain, isi halaman tata kelola, kebijakan sanksi bertahap.
