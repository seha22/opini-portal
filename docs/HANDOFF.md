# HANDOFF — Opini Portal

Terakhir diperbarui: 6 Des 2026 (WIB), akhir F1.

## Status
- **F0 selesai**: fork `seha22/opini-portal` (upstream `forem/forem`), branch `staging`, dev env jalan, smoke test lulus.
- **F1 selesai** (fondasi konfigurasi): branding sementara, locale `id` (penuh), 9 kanal, navigasi kanal, 5 halaman tata kelola DRAFT, batas 4 tag (sudah bawaan). Detail di bagian "F1" di bawah.
- F2–F7 belum dimulai (lihat `docs/rencana.md`).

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
F1 hanya menyentuh 3 berkas inti (kecil, risiko konflik merge rendah):
1. `app/views/layouts/application.html.erb` baris 2: `<html lang="en">` → `<html lang="<%= I18n.locale %>">` agar atribut `lang` mengikuti locale aktif (SEO/aksesibilitas). Dampak upstream: konflik kecil bila baris itu berubah; mudah diselesaikan ulang.
2. `app/lib/constants/settings/user_experience.rb`: tambah `"id" => "Bahasa Indonesia"` ke `SUPPORTED_LOCALES`.
3. `spec/lib/constants/settings/user_experience_spec.rb`: satu contoh uji baru untuk `id`.
Selebihnya F1 = berkas baru (tanpa konflik merge). Perubahan F0 hanya dokumentasi: `AGENTS.md` (digabung dengan aturan upstream, isi Forem dipertahankan), `CLAUDE.md` (symlink ke `AGENTS.md`, sebelumnya berisi `@AGENTS.md`), `docs/spesifikasi-modifikasi.md`, `docs/rencana.md`, `docs/HANDOFF.md`.

## Catatan & jebakan
- `bin/setup` menjalankan `bundle config cache_all true` + `bundle install` sehingga mengubah `vendor/cache`; perubahan itu sudah dibatalkan (`git checkout -- vendor/cache`). Jangan commit.
- `bin/setup` pertama gagal di `db:prepare` karena Postgres meminta password via `::1`; diatasi dengan mengizinkan `trust` untuk koneksi loopback (dev saja).
- Aturan upstream meminta perubahan instruksi AI direplikasi ke `.cursorrules`, `.windsurfrules`, `.github/copilot-instructions.md`. Bagian "Proyek Opini Portal" di `AGENTS.md` bersifat khusus fork dan belum direplikasi ke berkas itu; putuskan bila alat lain dipakai.
- Peringatan `[DEPRECATION] Template.register_tag` (Liquid) dari upstream, abaikan.
- Sumber daya box saat setup: RAM 15 GiB total (~11 GiB tersedia), disk `/workspace` 125 GB (61 GB bebas), 8 vCPU.

## F1 — Fondasi konfigurasi (selesai 6 Des 2026)
**Cara menerapkan ke lingkungan mana pun** (idempoten, aman diulang): `bin/rails opini:setup`.
ENV opsional untuk mengganti branding tanpa ubah kode: `OPINI_COMMUNITY_NAME`, `OPINI_TAGLINE`, `OPINI_DESCRIPTION`, `OPINI_MEMBER_LABEL`, `OPINI_PRIMARY_COLOR` (default "Opini Portal", `#1d4ed8`). Tanpa ENV, task tidak menimpa nilai yang sudah diubah admin. Kecuali: tag kanal (nama tampilan, ringkasan, warna) selalu disamakan dengan definisi di kode (kanonik). Logo tidak diatur task; unggah via Admin > Customization > Config.

Berkas baru:
- `lib/tasks/opini.rake` (task `opini:setup`), `app/services/opini/setup.rb` (daftar `CHANNELS` & `PAGES`, logika), `app/services/opini/page_content.rb` (teks placeholder halaman), `spec/services/opini/setup_spec.rb`.
- Locale `id`: 60 berkas `config/locales/**/id.yml` / `*.id.yml`, setara satu-satu dengan semua berkas `en` (7.361 baris en ↔ 7.245 baris id; kunci daun identik, variabel interpolasi identik, divalidasi skrip + `spec/i18n_spec.rb` lulus). Terjemahan dibuat mesin; **perlu review bahasa oleh penutur asli** (terutama admin, istilah teknis, nada). Lingkup: seluruh UI publik, auth, editor, dasbor, pengaturan, email, devise, moderasi, admin. Bagian yang sengaja dibiarkan: nama merek (Forem, DEV++, Medium), nama peran/sumber daya di admin (mis. "Admin Sumber Daya: Article"), nama bahasa pemrograman/embed liquid.
- Default locale `id` diatur oleh `opini:setup` (`Settings::UserExperience.default_locale`, `Settings::General.default_content_language`). Locale `en/fr/pt` tidak berubah.

Konfigurasi (via DB lewat `opini:setup`):
- 9 Tag terkurasi (`supported`): opini, nasional, ekonomi, teknologi, humaniora, budaya, kesehatan, perjalanan, hiburan. Nama tampilan di `Tag#pretty_name`, ringkasan di `short_summary`, warna latar berbeda per kanal.
- Navigation Links: 9 kanal (section default, `/t/<slug>`, posisi 11–19) + 5 tautan tata kelola (section other → footer): Tentang Portal `/about`, Pedoman Komunitas & Komentar `/code-of-conduct`, Ketentuan Penggunaan `/terms`, Kebijakan Privasi `/privacy`, Kontak Pengaduan `/contact`.
- Pages (slug sama dengan route bawaan Forem, top-level) dengan banner **DRAFT — menunggu review pemilik portal** dan penanda `<!-- opini:managed -->`. Halaman yang sudah ada tanpa penanda tidak ditimpa. Footer bawaan sudah merender Navigation Links, jadi tidak ada ubah kode footer.
- Batas tag per artikel: sudah 4 bawaan (`Article::MAX_TAG_LIST_SIZE = 4`, `app/models/article.rb`); tidak perlu ubah. Pembagian "1 kanal utama + maks 3 tag tambahan" di form → F4.

Catatan/risiko:
- Navigation Links bawaan Forem (`navigation_links:create`, mis. Reading List, Contact, Code of Conduct, Privacy, Terms berbahasa Inggris) bisa muncul ganda di staging/produksi baru; hapus manual lewat Admin > Navigation Links bila terjadi (di dev hanya ada "Home").
- Nama kanal di navigasi bukan lewat i18n (disimpan di DB), jadi tidak ikut berganti saat locale diganti.
- Alamat surel pengaduan dan target waktu tanggapan di halaman Kontak masih placeholder.
- `spec/lib/constants/settings/user_experience_spec.rb:31` punya 1 offense rubocop `Style/WordArray` dari upstream (bukan dari F1), dibiarkan.
- Aturan instruksi AI: `.cursorrules`, `.windsurfrules`, `.github/copilot-instructions.md` kini identik dengan `AGENTS.md` (bagian "Proyek Opini Portal" ikut direplikasi).
- Pengujian: `spec/i18n_spec.rb`, `spec/lib/constants/settings/user_experience_spec.rb`, `spec/services/opini`, `spec/requests/pages_spec.rb`, `spec/requests/stories/tagged_articles_spec.rb` lulus; HTTP 200 di `/`, `/t/opini`, `/about`, `/code-of-conduct`, `/terms`, `/privacy`, `/contact`.

## Langkah berikutnya
1. Review/merge `staging` → `main` lewat PR bila diperlukan.
2. **F2** (beranda editorial) saat user memberi aba-aba.
3. Hal menunggu user: nama final/domain, review isi 5 halaman DRAFT (termasuk alamat surel pengaduan), kebijakan sanksi bertahap, review bahasa locale `id`, logo, kredensial R2 (saat F6).
