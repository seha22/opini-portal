# HANDOFF — Opini Portal

Terakhir diperbarui 6 Des 2026 (WIB).

## Status
- **F0 selesai**: fork `seha22/opini-portal` (upstream `forem/forem`), branch `staging`, dev env jalan, smoke test lulus.
- **F1 selesai** (fondasi konfigurasi): branding sementara, locale `id` (penuh), 9 kanal, navigasi kanal, 5 halaman tata kelola DRAFT, batas 4 tag (sudah bawaan). Detail di bagian "F1" di bawah.
- **F6 sebagian**: staging live di Coolify, storage R2 (lewat proxy app). Detail di bagian "F6" di bawah.
- **F2 selesai** (6 Des 2026) dan sudah ikut ter-deploy ke staging bersama F3 (6 Des 2026, malam).
- **F3 selesai dan sudah di-deploy ke staging** (6 Des 2026, malam WIB): kartu bergaya berita + halaman baca (flag `opini_article` dinyalakan lewat `opini:setup`). Revisi keputusan user (hero `large`, share di header) ikut ter-deploy (commit `b82f309a7`).
- F4, F5 dan F7 belum dimulai (lihat `docs/rencana.md`).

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

Perubahan F2 terhadap `c8e4c70ec` dan dampaknya saat merge upstream:

- `app/controllers/stories_controller.rb` bertambah 3 baris (termasuk satu baris kosong). `include Opini::HomeRendering` dan cabang `return render_opini_home if opini_home?` di `handle_base_index` mengarahkan permintaan HTML ke `/` tanpa `timeframe`, `feed_type`, atau `tag` ke beranda editorial saat flag aktif. Saat merge, periksa posisi cabang sesudah penanganan `agent_page_request?` dan sebelum pengisian feed bawaan.
- `app/views/layouts/application.html.erb` menambah guard `!@opini_home` untuk melewati preload feed, billboard, dan sidebar bawaan di beranda editorial. Satu baris merender `opini/channel_bar` setelah top bar saat flag aktif. Saat merge, pertahankan guard dan letak render jika upstream mengubah blok preload atau header.
- `app/assets/stylesheets/views.scss` menambah satu import `opini/home` ke build CSS. Pertahankan import jika upstream menata ulang daftar stylesheet.
- `config/locales/views/main/id.yml` mengubah `create_post` dari “Buat Tulisan” menjadi “Tulis”. Label ini juga dipakai di menu pengguna. Saat merge, cek apakah upstream memindahkan kunci atau mengubah pemakainya.
- `docker-compose.coolify-staging.yml` meneruskan `OPINI_COMMUNITY_NAME` dengan default kosong dan memakai ENV branding sebagai *seed* untuk nilai kosong, bawaan Forem, atau placeholder fork. `OPINI_FORCE_BRANDING` (default `false`) mengizinkan penimpaan setelan admin saat `true`. `OPINI_HOME_ENABLED` (default `true`) mengatur inisialisasi flag oleh setup. Compose ini khusus fork. Pertahankan pemetaan ENV jika konfigurasi deploy diselaraskan dengan upstream.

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
- `opini:setup` mengisi `Settings::UserExperience.default_locale` dan `Settings::General.default_content_language` dengan `id` bila masing-masing masih bernilai `en`. Gunakan `OPINI_FORCE_LOCALE=true` untuk menetapkan keduanya ke `id` secara eksplisit. Setelan yang sengaja dikembalikan admin ke `en` dianggap sebagai nilai bawaan.

Konfigurasi (via DB lewat `opini:setup`):
- 9 Tag terkurasi (`supported`): opini, nasional, ekonomi, teknologi, humaniora, budaya, kesehatan, perjalanan, hiburan. Nama tampilan di `Tag#pretty_name`, ringkasan di `short_summary`, warna latar berbeda per kanal.
- Navigation Links: 9 kanal (section default, `/t/<slug>`, posisi 11–19) + 5 tautan tata kelola (section other → footer): Tentang Portal `/about`, Pedoman Komunitas & Komentar `/code-of-conduct`, Ketentuan Penggunaan `/terms`, Kebijakan Privasi `/privacy`, Kontak Pengaduan `/contact`.
- Pages (slug sama dengan route bawaan Forem, top-level) dengan banner **DRAFT — menunggu review pemilik portal** dan penanda `<!-- opini:managed -->`. Halaman yang sudah ada tanpa penanda tidak ditimpa. Footer bawaan sudah merender Navigation Links, jadi tidak ada ubah kode footer.
- Batas tag per artikel: sudah 4 bawaan (`Article::MAX_TAG_LIST_SIZE = 4`, `app/models/article.rb`); tidak perlu ubah. Pembagian "1 kanal utama + maks 3 tag tambahan" di form → F4.

Catatan/risiko:
- `opini:setup` menangani duplikat Navigation Links bawaan Forem yang cocok dengan nama dan URL asli. Tautan yang telah disunting dapat ditinjau lewat Admin > Navigation Links.
- Nama kanal di navigasi bukan lewat i18n (disimpan di DB), jadi tidak ikut berganti saat locale diganti.
- Alamat surel pengaduan dan target waktu tanggapan di halaman Kontak masih placeholder.
- `spec/lib/constants/settings/user_experience_spec.rb:31` punya 1 offense rubocop `Style/WordArray` dari upstream (bukan dari F1), dibiarkan.
- Aturan instruksi AI: `.cursorrules`, `.windsurfrules`, `.github/copilot-instructions.md` kini identik dengan `AGENTS.md` (bagian "Proyek Opini Portal" ikut direplikasi).
- Pengujian: `spec/i18n_spec.rb`, `spec/lib/constants/settings/user_experience_spec.rb`, `spec/services/opini`, `spec/requests/pages_spec.rb`, `spec/requests/stories/tagged_articles_spec.rb` lulus; HTTP 200 di `/`, `/t/opini`, `/about`, `/code-of-conduct`, `/terms`, `/privacy`, `/contact`.

## F6 — Staging Coolify (sebagian, 6 Des 2026)
- URL: `http://opini-staging.168.110.210.173.sslip.io` (domain sslip.io bawaan, HTTP saja; DNS tidak diubah).
- Coolify: project `opini-portal` (uuid `kk8pfun1qyius1im33x6ig4r`), env `staging`, app `opini-portal-staging`
  (uuid `tvgcjwg8vq3bvynybd8ee63n`), build pack Docker Compose dari repo publik, branch `staging`, auto-deploy **mati**
  (deploy manual lewat API/UI). Tidak ada resource lain di Coolify yang disentuh.
- Server: VPS Oracle **aarch64 (ARM64)**, 2 vCPU, 12 GB RAM, disk 96 GB. Image dibangun di server (~10–15 menit build penuh).
- Pemakaian memori setelah up (cgroup, 6 Des 2026): web ~510 MiB (puma 2 worker), sidekiq ~410 MiB, postgres ~47 MiB,
  redis ~6 MiB (total ~1 GiB). RAM tersedia host: ~8,5 GB sebelum deploy, ~8,3 GB sesudah.
- Compose: `docker-compose.coolify-staging.yml` (root repo); panduan: `deploy/coolify/README.md`.
  Migrasi otomatis saat web boot (`AUTO_PREPARE_DB=true` → `app_initializer:setup`).
- Setelan Coolify penting: `inject_build_args_to_dockerfile=false`. Kalau `true`, Coolify menyuntik semua env
  (termasuk `APP_DOMAIN`) sebagai ARG build sehingga `assets:precompile` mencoba konek DB dan build gagal,
  dan rahasia ikut masuk metadata image.
- Env rahasia hanya di Coolify (`SECRET_KEY_BASE`, `POSTGRES_PASSWORD`, `FOREM_OWNER_SECRET`, `AWS_ID`, `AWS_SECRET`).
- Menjalankan perintah di container (tanpa SSH/terminal): scheduled task Coolify berstatus nonaktif yang dieksekusi manual
  (`POST /api/v1/applications/<app>/scheduled-tasks/<task>/execute`): `opini-setup` (web, `bin/rails opini:setup`),
  `diag-web|sidekiq|postgres|redis` (pemakaian memori cgroup).
- Admin pertama: daftar di `/enter?state=new-user` dengan *Forem Owner Secret*; secret disimpan di box,
  `/workspace/opini-portal-secrets/staging-admin.txt` (chmod 600), tidak di repo.
- Storage: Cloudflare R2 bucket `opini-portal-staging` (privat). Gambar dilayani lewat proxy baca-saja
  `GET /storage/uploads/...` (`app/controllers/opini/storage_proxy_controller.rb` + 1 baris route di `config/routes.rb`,
  aktif bila `OPINI_STORAGE_PROXY=true`). Tidak ada perubahan pada carrierwave/fog: initializer sudah mendukung
  `AWS_ENDPOINT`, `AWS_PATH_STYLE`, region `auto`. Catatan R2: `x-amz-acl public-read` saat PUT diterima, tapi GET ACL
  tidak didukung (jangan panggil `fog file.public_url` tanpa asset host).
- Jebakan: dari box agen, DNS `*.sslip.io` dibelokkan proxy egress (balasan 500 "Pingora"); uji dengan
  `curl -H "Host: opini-staging.168.110.210.173.sslip.io" http://168.110.210.173/...`. Dari internet normal tidak masalah.
- Sisa F6: HTTPS (Let's Encrypt untuk sslip.io atau domain final), URL publik R2 (r2.dev/domain kustom, ubah
  `CARRIERWAVE_ASSET_HOST`), SMTP (`SMTP_*`, email saat ini tidak terkirim), uji unggah cover + redeploy, backup Postgres.

## F2 — Beranda editorial

- Kelola `opini_home` lewat Admin > Feature Flags. Flag mati secara bawaan. Untuk mengaktifkannya di staging, deploy F2 lalu jalankan task Coolify `opini-setup` (`bin/rails opini:setup`). Task menyalakan flag hanya jika belum pernah dibuat dan melewati inisialisasi bila `OPINI_HOME_ENABLED=false`.
- Beranda memakai konten editorial yang sama untuk semua pembaca. Tab Pilihan memakai `featured`. Jika belum ada artikel `featured`, hero menampilkan artikel terpopuler pekan ini.
- TTL cache fragmen adalah 5 menit untuk hero, 90 detik untuk feed, 10 menit untuk sidebar, 30 menit untuk tren, dan 1 jam untuk baris kanal. TTL edge 60 detik.
- QA lokal di Chrome headless mencatat `scrollWidth = innerWidth` pada lebar 1280 dan 390 px, tanpa overflow horizontal. Tangkapan layar di box ada di `/workspace/opini-shots/f2-desktop.png` dan `/workspace/opini-shots/f2-mobile.png`. “Muat lagi” menambahkan 14 kartu, memindahkan fokus, dan mengumumkan hasil.

Berkas baru sejak `c8e4c70ec`:

- Controller, helper, dan layanan: `app/controllers/concerns/opini/home_rendering.rb`, `app/helpers/opini/home_helper.rb`, `app/services/opini/{channels.rb,home.rb,home/queries.rb}`.
- Tampilan: `app/views/opini/_channel_bar.html.erb` dan `app/views/opini/home/{index,_feed,_feed_tabs,_hero,_hero_headline,_hero_pick,_sidebar,_sidebar_authors,_sidebar_channels,_sidebar_popular,_trending,_write_cta}.html.erb`.
- Aset: `app/assets/stylesheets/opini/_home.scss` dan `app/javascript/packs/{opiniChannelBar,opiniHome}.js`. Deploy perlu build aset untuk CSS dan pack baru.
- Locale: `config/locales/views/opini/{en,fr,id,pt}.yml`.
- Pengujian: `app/javascript/packs/__tests__/opiniHome.test.js`, `spec/requests/opini/home_spec.rb`, `spec/services/opini/{channels_spec.rb,home/queries_spec.rb}`. `app/services/opini/setup.rb` dan `spec/services/opini/setup_spec.rb` merupakan berkas F1 yang diperbarui di F2.
- Dokumen: [docs/opini-f2-plan.md](opini-f2-plan.md) dan [docs/opini-f2-review.md](opini-f2-review.md).

Catatan yang ditunda:

- Butir M-2–M-12, termasuk cache feed, tren, dan sidebar yang masih berlapis. [Review F2](opini-f2-review.md)
- ESLint frontend gagal karena konfigurasi bawaan `eslint-config-preact` tidak kompatibel dengan ESLint 8. Saat seluruh suite Jest dijalankan, 7 suite upstream di luar F2 gagal. Hasilnya belum dibandingkan dengan baseline.
- Feed masih memakai kartu bawaan Forem hingga F3. Pengunjung anonim di bawah 768 px membuka pencarian lewat ikon Cari di baris kanal, dengan top bar bawaan Forem. Topik tren di dev menampilkan tag berbahasa Inggris dari data seed.

## F3 — Kartu artikel & halaman baca (selesai dan di-deploy ke staging 6 Des 2026)

- Flag baru `opini_article` (Admin > Feature Flags; mati secara bawaan; `opini:setup` menyalakannya hanya bila flag belum pernah ada, kecuali `OPINI_ARTICLE_ENABLED=false`; compose staging meneruskan `OPINI_ARTICLE_ENABLED` default true). Flag mati = halaman artikel bawaan Forem utuh. Beranda opini (flag `opini_home`) memakai kartu baru tanpa flag tambahan.
- Berkas inti yang diubah: (1) `app/views/articles/show.html.erb`: satu variabel `opini_article`, cabang `elsif` meta (render `opini/articles/meta`), kelas `opini-article` pada `<article>`, render `opini/articles/kicker` di awal header meta, render `opini/articles/share` (placement header) setelah `<h1>`, render `opini/articles/footer` sebelum `articles/full_comment_area`, dan cabang pertama pada blok bottom content (dilewati saat flag aktif karena artikel terkait dirender di footer). Risiko merge: konflik kecil bila upstream mengubah blok-blok itu. (2) `app/assets/stylesheets/views.scss`: dua `@import` (`opini/card`, `opini/article`). Bug upstream `twitter:creator` kosong tidak diubah di berkas bawaan; hanya diperbaiki di meta versi Opini.
- Berkas lain yang diubah: `app/helpers/opini/home_helper.rb` (badge menyertakan `bg`/`fg`), `app/views/opini/home/{_feed,_sidebar_popular}.html.erb` (memakai kartu baru), `app/assets/stylesheets/opini/_home.scss` (hapus gaya `.opini-popular__*`), `spec/requests/opini/home_spec.rb` (selektor), `config/locales/views/opini/{id,en,fr,pt}.yml`.
- Berkas baru: `app/services/opini/{excerpt,reading}.rb`, `app/helpers/opini/{card_helper,reading_helper}.rb`, `app/views/opini/articles/_{card,meta,kicker,share,author_box,related,footer}.html.erb`, `app/assets/stylesheets/opini/{_card,_article}.scss`, `app/javascript/packs/opiniArticle.js` (+ `__tests__/opiniArticle.test.js`), `lib/tasks/opini_demo.rake` (`bin/rails opini:demo`, hanya development), spec: `spec/requests/opini/article_spec.rb`, `spec/services/opini/{excerpt,reading}_spec.rb`, `spec/helpers/opini/card_helper_spec.rb`.
- Kartu: varian `large`, `list`, `compact`; judul menjadi satu tautan utama (stretched link). Hero beranda memakai kartu `large` (label Pilihan Redaksi/fallback dipertahankan); partial `_hero_headline.html.erb` dihapus. `alt` cover kartu tetap kosong (keputusan user).
- Cache: ID artikel terkait/penulis di `Rails.cache` (kunci memuat id + `updated_at`, TTL 30 menit); HTML di fragment cache dengan `opini_cache_key` (locale + status login). Tanpa `current_user`.
- Ditunda: caption/sumber cover (F4, perlu kolom DB), alt gambar cover bawaan di `show.html.erb` masih berbahasa Inggris ("Cover image for ..."). Tombol Ikuti ada di sidebar dan kotak penulis, belum di blok metadata header. Screenshot revisi: `/workspace/opini-shots/f3-*.png`.

Revisi keputusan user (6 Des 2026, setelah F3 awal):
- Hero merender `opini/articles/card` varian `large` (`heading: 2`, `priority: true` → `fetchpriority="high"` hanya di hero). Picks kanan tetap `_hero_pick`.
- Tombol WhatsApp + Salin tautan juga di header halaman baca (setelah `<h1>`). Partial share punya `placement` (`header`/`footer`) agar id heading unik; varian CSS `opini-share--header` lebih ringkas. JS `opiniArticle.js` tidak diload dua kali.

Deploy staging F3 (6 Des 2026, disetujui user): aplikasi `opini-portal-staging` (deployment `ik2ulin2ldwxaapofqa6vejc`) finished, web/postgres/redis/sidekiq healthy, durasi sekitar 6 menit 12 detik (20:05–20:11 WIB). Task `opini-setup` sukses: branding admin (DikabarinAja + logo) tidak ditimpa, flag `opini_home` sudah ada tidak diubah, flag `opini_article` dinyalakan. Verifikasi `curl -H "Host: opini-staging.168.110.210.173.sslip.io" http://168.110.210.173/` → HTTP 200, markup `opini-home` / `opini-feed` / `opini-channel-bar` ada, teks "Beranda DikabarinAja", feed "Belum ada tulisan." (belum ada artikel di staging, jadi hero dan kartu belum tampil). `/enter`, `/about`, `/t/opini` juga 200. Catatan: `<title></title>` pada beranda staging masih kosong (perlu dicek apakah ini sudah ada sebelumnya).

## Langkah berikutnya
1. F3 sudah di-deploy ke staging (6 Des 2026 malam WIB). Staging belum punya artikel, jadi hero/kartu/halaman baca belum bisa dilihat di sana sampai ada tulisan. Branding DikabarinAja utuh; flag `opini_article` sudah menyala.
2. Lanjut ke F4 (profil penulis & form tulis) setelah user setuju. Data contoh dev: `bin/rails opini:demo`.
3. Review/merge `staging` → `main` lewat PR bila diperlukan.
4. Hal menunggu user: nama final/domain, review isi 5 halaman DRAFT (termasuk alamat surel pengaduan), kebijakan sanksi bertahap, review bahasa locale `id`, logo. Pilihan URL publik R2 untuk produksi.
