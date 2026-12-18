# HANDOFF — Opini Portal

Terakhir diperbarui 13 Des 2026 (WIB).

## Status
- **OD-17 perbaikan (13 Des 2026, di-deploy ke staging 13 Des 2026 08.34 WIB, deployment `cfknokebpji5g6miomdtnsem`, commit `61763bc9e`):** error 500 ditemukan pada POST create/PATCH update dengan input tertentu, bukan pada halaman index/new (keduanya 200 di staging, dicek ulang 13 Des 05.50 WIB).
  - Direproduksi di staging (runner + sesi integrasi sebagai admin) dan lokal: billboard dengan `browser_context`/`special_behavior`/`isolate_content`/`display_to` = "" memberi 500 (`PG::NotNullViolation`); billboard dengan `organization_id` yang tidak ada memberi 500 (`PG::ForeignKeyViolation fk_rails_ca571cb23e`); event dengan `organization_id` atau `page_id` yang tidak ada memberi 500 (`fk_rails_163b5130b5`, `fk_rails_4fb4636be6`). Create dengan input normal tetap 302.
  - Hasil deploy: `/` dan `/up` 200; sebagai admin index dan new billboard/event 200; create billboard normal 302; billboard dengan `browser_context=""` 302 (default `all_browsers`); billboard dengan organization_id tidak ada 200 (form ulang); event normal 302; event dengan organization_id atau page_id tidak ada 422 dengan pesan validasi. Data uji dihapus (Billboard 0, Event 0), cache dibersihkan, task sementara dihapus (sisa 10).
  - Catatan: belum terbukti bahwa user memang mengirim input seperti ini. Form normal mengirim nilai default yang terpilih, jadi mohon konfirmasi langkah/isian user bila error masih muncul setelah deploy. Log web tidak tersedia lewat API Coolify (hanya log Sidekiq).
  - Masih bisa 500 (di luar perbaikan ini, hanya lewat request yang dimanipulasi, bukan dari form normal): `type_of` billboard kosong, dan nilai enum yang tidak dikenal (`ArgumentError`, mis. `browser_context=zzz`).
  - `app/controllers/admin/billboards_controller.rb` (inti): `billboard_params` membuang nilai kosong untuk `browser_context`, `display_to`, `isolate_content`, `special_behavior` (kolom NOT NULL ber-default). Kalau dibiarkan, `""` di-cast ke nil dan memicu `PG::NotNullViolation`. Hasilnya: create memakai default kolom, update mempertahankan nilai lama.
  - `app/models/billboard.rb` (inti): validasi `organization` harus ada bila `organization_id` diisi atau berubah, supaya ID yang tidak ada tidak memicu `PG::ForeignKeyViolation`. Form dirender ulang dengan status 200.
  - `app/models/event.rb` (inti): validasi yang sama untuk `user`, `organization`, `page`. Form dirender ulang dengan status 422.
  - Sudah dicek: `billboard_campaign_id` sudah divalidasi bawaan; `audience_segment_id` tidak punya FK, jadi tidak 500.
  - Dampak merge upstream kecil: tambahan beberapa baris, semua diberi komentar `Fork Opini Portal (OD-17)`. Tidak ada migrasi.
  - Spec regresi ada di `spec/requests/admin/billboards_spec.rb` dan `spec/requests/admin/events_spec.rb`.
- **OD-17: investigasi awal (lihat perbaikan di atas).**
  - Log Coolify yang tersedia hanya berisi log Sidekiq (tidak ada baris request web), `log/production.log` kosong, jadi stack trace tidak bisa diambil dari log.
  - Reproduksi di staging lewat `bin/rails runner` + sesi integrasi sebagai admin (user id 1, satu-satunya admin), tanpa mengubah kode: `GET` index, new, edit, show untuk `/admin/customization/billboards` dan `/admin/content_manager/events` semuanya **200**; `POST` create billboard **302**; `POST` create event valid **302**, event/billboard tidak valid **422/200** (render ulang form). Lokal (branch `staging`, seed dev) juga 200/302/422 untuk index, new, create.
  - Data staging sebelum uji: 0 billboard, 0 event, 24 placement area config. Tidak ada indikasi penyebab dari Sprint 1/2 (tidak ada berkas admin yang diubah sejak `bb7b017b1`).
  - Record uji yang dibuat saat diagnosis (3 billboard "od17p", 1 event "od17ev") sudah dihapus; jumlah kembali 0. 69 scheduled task sementara diagnosis dihapus, tersisa 10 task lama.
  - Perlu dari user: waktu kejadian, URL persis (index, new, atau setelah submit), langkah yang dilakukan, dan tangkapan layar. Bila error muncul lagi, ambil stack trace segera.
- **Deploy staging Sprint 1 + Sprint 2 (11 Des 2026, selesai 08.13 WIB, disetujui user):** deployment `ukiptxutr4gjigptdkdkvkxx`, commit terdeploy `1a4b3f8dd` (Sprint 1A/1B + Sprint 2A-2D). `/up` 200, home 200. Tidak ada migrasi baru (semua migrasi `up`).
  - `opini:uiux:apply[dry_run]`: 2 perubahan akan diterapkan (`explain_article_kinds`: bagian Jenis tulisan di `/kriteria-kurasi`; `update_program_topic_instructions`: `/program-topik`). Apply: **2 perubahan diterapkan**. Apply kedua dan `opini:uiux:status`: "tidak ada perubahan".
  - `opini:config:status`: `primary_channels = opini, nasional, ekonomi, teknologi, humaniora, budaya`; `ranking_widgets_min_articles = 30`. Cache Rails dibersihkan (`Rails.cache.clear`).
  - HTTP: beranda memuat 8 tulisan (hero + 4 pendamping + 3 daftar Terbaru), footer tampil, sidebar/widget peringkat tidak dirender (8 < 30), tidak ada angka 7/30 hari, baris kanal 6 utama + "Lainnya" (Kesehatan & Wellness, Kisah & Perjalanan, Hiburan & Komunitas). Anonim melihat "Buat akun" di header (tombol Tulis hanya untuk yang login); login penulis uji: satu tombol Tulis di header (desktop) plus item "Tulis" di menu pengguna. Artikel: judul/byline di atas sampul, preload Source Serif 4 (200, 51 KB, `font-display: swap`, isi 18 px/30,6 px), tanpa sidebar kanan, lima kategori nilai (Aktual, Inspiratif, Bermanfaat, Menarik, Unik), sampul ber-alt. `/kriteria-kurasi` memuat penjelasan empat jenis tulisan; `/program-topik` mengarah ke Tulis di header. Tidak ada `http://opini-staging` di halaman yang dicek. Label jenis hanya muncul pada 2 dari 8 tulisan karena 6 tulisan lama belum punya `opini_kind`.
  - Sisa: hasil pencarian masih menampilkan "Add Comment" (dan aria-label "Add a comment to post ...") dari JS lama `app/assets/javascripts/utilities/buildArticleHTML.js`. Tanggal mengikuti bahasa browser (`navigator.language`): browser berbahasa Inggris menampilkan "Dec 6", browser Indonesia "6 Des".
  - Screenshot 390 px dan 1280 px: `/workspace/opini-notes/shots-sprint2/`. Tidak ada overflow horizontal.
  - 13 scheduled task sementara dihapus (3 lama + 10 yang dibuat saat deploy ini); tersisa 10 task lama.
- **Deploy staging UX1-UX3 (10 Des 2026, selesai 05.35 WIB, disetujui user):** deployment `mdeoptyhwdkhserqznl0mafq`, commit terdeploy `25f1d21a4`, `/up` 200, aset dibangun ulang (CSS memuat `.opini-channel-empty` dan aturan footer UX2). `opini:uiux:apply[dry_run]` lalu `opini:uiux:apply`: 15 perubahan diterapkan (8 banner DRAFT, catatan internal artikel Seha 6 baris, judul+tautan "Pedoman Komunitas", hapus "Hiburan & Sport", 3 tautan halaman bantuan). `opini:uiux:status`: tidak ada perubahan tersisa. Cek HTTP semua 200: 8 halaman bantuan tanpa DRAFT, artikel Seha tanpa catatan (paragraf penutup asli utuh), artikel Huang "Fakta · Belum terverifikasi", `/faq` dan halaman masuk Indonesia, footer tanpa "Hiburan & Sport" + 3 tautan bantuan + "Pedoman Komunitas", tab Pilihan tersembunyi, tanggal "Des", empty state 4 kanal kosong. Catatan: feed Terbaru halaman 1 masih menampilkan artikel hero karena seluruh isi feed halaman 1 ada di hero (fallback situs kecil di `feed_ids`); tab Terpopuler dan sidebar Terpopuler sudah tanpa hero. 3 scheduled task sementara dihapus, tersisa 10 task lama.
- **Deploy staging UX4-UX6 (10 Des 2026, selesai 13.37 WIB, disetujui user):**
  - Deploy 1 `hvk0olhvcyexqzmatecqs3gj`: commit `53734f274` (UX4 `5ff0e76cc`, UX5 `d15e0d5c1`, UX6 `8d77b7573`). `opini:uiux:apply[dry_run]` lalu apply: **15 perubahan** (heading `/code-of-conduct` -> "# Pedoman Komunitas DikabarinAja"; `https_asset_urls`: articles.main_image 5, social_image 1, cached_user 4, body_markdown 1, Settings original_logo + resized_logo; `logo_aspect_ratio` 160 / 80). Apply kedua dan status: "tidak ada perubahan".
  - Cek HTTP menemukan sisa `http://` di og:image dan twitter:image profil `/seha`: `profiles.data` (store_accessor social_image) dan `organizations.social_image` belum dicakup UX6. Perbaikan kode `bb7b017b1` (tambah dua sub-langkah di `https_asset_urls`, spec 62/0, rubocop bersih).
  - Deploy 2 `xw6euulili57tbdatz2jfxdt`: commit `bb7b017b1`. Dry-run lalu apply: **2 perubahan** (profiles.data 1, organizations.social_image 1). Apply kedua dan status: "tidak ada perubahan".
  - HTTP (19 halaman: beranda, 3 kanal, 2 artikel, 3 profil, `/code-of-conduct`, `/enter`, `/about`, `/faq`, `/terms`, `/privacy`, 3 halaman bantuan, `/contact`): semua 200, **0** kemunculan `http://opini-staging`. Dek, `#bagikan` (satu area), breadcrumb + BreadcrumbList, "Diperbarui" (artikel Seha), fallback bio `/seha`, kartu editorial kanal `/t/ekonomi`, heading "Pedoman Komunitas", logo header 160x80 https, atribusi Forem ada.
  - Lighthouse before -> after: Best Practices 78-79 -> 100 semua halaman; SEO /enter 92 -> 100; a11y /enter 92 -> 100, kanal 91/96 -> 96/100. Sisa a11y: `link-name` tautan Algolia di `_top_bar.html.erb` (server-rendered, desktop) dan logo `/enter` tanpa ukuran. Tabel lengkap di `docs/qa-rilis.md`.
  - Scheduled task sementara (termasuk `f7tmp-f8x-loc1`) dihapus; tersisa 10 task lama.
- **Rencana UI/UX (9 Des 2026, malam WIB):** user mengirim audit UI/UX (PDF 7 halaman). Rencana perbaikan ditulis di [rencana-uiux.md](rencana-uiux.md), hanya perencanaan, tanpa perubahan kode/deploy. Verifikasi staging: banner DRAFT di 8 halaman bantuan, catatan internal di artikel sorotan Seha, label Fakta vs "belum terverifikasi", 4 kanal kosong, tab Pilihan kosong, duplikat footer "Hiburan & Sport", duplikasi artikel hero/feed/sidebar, tanggal "Dec" dan "about ... lalu" (locale id tanpa nama bulan dan `datetime.distance_in_words`), `/faq` placeholder Inggris, halaman masuk "Welcome!/Password/Remember me", URL gambar `http://`. Menunggu keputusan user Q1-Q12.
- **F0 selesai**: fork `seha22/opini-portal` (upstream `forem/forem`), branch `staging`, dev env jalan, smoke test lulus.
- **F1 selesai** (fondasi konfigurasi): branding sementara, locale `id` (penuh), 9 kanal, navigasi kanal, 5 halaman tata kelola DRAFT, batas 4 tag (sudah bawaan). Detail di bagian "F1" di bawah.
- **F6 sebagian**: staging live di Coolify, storage R2 (lewat proxy app). Detail di bagian "F6" di bawah.
- **F2 selesai** (6 Des 2026) dan sudah ikut ter-deploy ke staging bersama F3 (6 Des 2026, malam).
- **F4 selesai dan sudah di-deploy ke staging** (6 Des 2026, malam WIB): profil, editor Opini, paksa v2, migrasi caption/catatan kurator. Flag `opini_editor` dan `opini_profile` dinyalakan lewat `opini:setup`.
- **F3 selesai dan sudah di-deploy ke staging** (6 Des 2026, malam WIB): kartu bergaya berita + halaman baca (flag `opini_article` dinyalakan lewat `opini:setup`). Revisi keputusan user (hero `large`, share di header) ikut ter-deploy (commit `b82f309a7`).
- **F5** implementasi lokal di `staging`, verifikasi RSpec berbasis database masih tertahan. Lihat [Panduan Moderasi](panduan-moderasi.md).
- **F7** desain disetujui 7 Des 2026 ([rencana](opini-f7-plan.md)). F7a dan F7b sudah di-commit di staging. F7c tersedia di perubahan lokal, menunggu regresi PostgreSQL dan aktivasi oleh orkestrator. Flag `opini_review` mati secara bawaan.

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
6. **Editor v2 dipaksa saat flag `opini_editor` aktif** (6 Des 2026). Preferensi `Users::Setting#editor_version` (v1/basic) diabaikan, tidak diubah di DB; artikel baru dan sunting selalu v2. Flag mati => perilaku upstream 100%.
   - Kode inti (hook 1 baris, tiap berkas diberi komentar "Fork Opini Portal"): `app/controllers/articles_controller.rb` (`edit`: `Opini::Editor.forced_version || (has_frontmatter? ? ...)`; `base_editor_assignments`: satu baris setelah `@version = ...`), `app/views/articles/_v2_form.html.erb` (opsi `to_json` dipindah ke variabel `article_json_options` tanpa mengubah daftarnya; saat flag aktif memakai `Opini::Editor.article_json`), `app/views/users/_customization.html.erb` (kartu "Writing"/pemilih editor disembunyikan saat flag aktif; kartu itu hanya berisi pemilih editor). Dampak merge: konflik kecil bila upstream mengubah baris-baris tersebut.
   - Logika di namespace: `Opini::Editor.forced_version`, `.article_json`, `.body_for_v2_editor`.
   - **Artikel lama ber-front-matter di v2**: kolom (judul, tag, deskripsi, cover, dll.) sudah diisi `Article#evaluate_front_matter` saat simpan, dan sudah ada di `data-article`. Yang dikirim ke editor hanya *isi* tanpa blok YAML (fixer `MarkdownProcessor::Fixer::FixAll` + `ContentRenderer.front_matter_parser`, sama dengan ContentRenderer), supaya judul/tag tidak muncul dua kali. Tidak ada tulis ke DB saat GET; format baru baru tersimpan saat penulis menyimpan dari v2.
   - **Berisiko / apa adanya**: bila parse gagal (`Psych::Exception`/`ContentParsingError`; ingat `ContentRenderer#has_front_matter?` mengembalikan true pada error) atau YAML tanpa `title`, `body_markdown` dikirim utuh (YAML tetap terlihat di textarea) dan editor tetap v2. Saat penulis menyimpan, YAML itu tetap diproses Forem seperti biasa (front matter menimpa kolom), jadi penulis perlu merapikannya manual.
   - Tes: `spec/requests/opini/editor_spec.rb` blok "forcing the rich (v2) editor when the flag is on".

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

Perubahan F5 terhadap `4a89c58ee` dan dampaknya saat merge upstream:

- `app/controllers/moderations_controller.rb` menandai respons artikel dan panel moderator `no-store`. Pertahankan header ini jika aksi dipindahkan saat merge.
- Partial `opini/moderation/_curator_note` menerima `viewer: current_user` dari pemanggil (view `opini/**` dilarang memakai `current_user` oleh spec home).
- `app/views/moderations/actions_panel.html.erb` dan `app/views/moderations/mod.html.erb` merender catatan kurator di luar cache fragmen CSS. Panel meneruskan label lokal sebagai atribut data. Pertahankan lokasi render pada HTML khusus moderator dan cocokkan atribut data dengan pack JS.
- `app/views/moderations/_mod_sidebar_left.html.erb` menerjemahkan label aksesibilitas navigasi. `app/views/moderations/modals/{_flag_user_modal,_unflag_user_modal,_suspend_user_modal,_unsuspend_user_modal}.html.erb` menerjemahkan isi modal dan memasok pesan validasi. Periksa baris markup yang sama bila upstream mengubah modal.
- `app/javascript/packs/{toggleUserFlagModal.js,toggleUserSuspensionModal.js,unpublishPostModal.jsx}` membaca label, judul, dan pesan lokal dari HTML panel/modal. Pertahankan kontrak dengan ERB dan jalankan `yarn build` saat merge.
- `app/javascript/packs/commentsPage.js` memakai i18n JS untuk persetujuan Pedoman Komunitas pada form utama. Teks persetujuan ada di `config/locales/{en,id,fr,pt}.yml`. Saat merge, periksa label form dan jalankan build aset.
- `app/views/pages/report_abuse.{fr,pt}.html.erb` memakai pengantar lokal yang juga dipakai templat baru `id`. Pertahankan partial formulir `feedback_messages/form` jika upstream mengubah laporan.
- `config/locales/views/feedback/{en,id,fr,pt}.yml` memasok pengantar laporan dan melengkapi formulir `fr` dan `pt`. `config/locales/views/moderations/id.yml` menyelaraskan label tindakan dengan istilah Pilihan. Periksa kunci UI jika upstream memindahkan terjemahan. Kategori yang disimpan Forem tetap sama.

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
- Pages (slug sama dengan route bawaan Forem, top-level) dengan penanda (banner DRAFT di F1 sudah dihapus di UX1, lihat bagian "UX1" di bawah) dan penanda `<!-- opini:managed -->`. Halaman yang sudah ada tanpa penanda tidak ditimpa. Footer bawaan sudah merender Navigation Links, jadi tidak ada ubah kode footer.
- Batas tag per artikel: sudah 4 bawaan (`Article::MAX_TAG_LIST_SIZE = 4`, `app/models/article.rb`); tidak perlu ubah. Pembagian "1 kanal utama + maks 3 tag tambahan" di form → F4.

Catatan/risiko:
- `opini:setup` menangani duplikat Navigation Links bawaan Forem yang cocok dengan nama dan URL asli. Tautan yang telah disunting dapat ditinjau lewat Admin > Navigation Links.
- Nama kanal di navigasi bukan lewat i18n (disimpan di DB), jadi tidak ikut berganti saat locale diganti.
- Alamat surel pengaduan dan target waktu tanggapan di halaman Kontak masih placeholder.
- `spec/lib/constants/settings/user_experience_spec.rb:31` punya 1 offense rubocop `Style/WordArray` dari upstream (bukan dari F1), dibiarkan.
- Aturan instruksi AI: `.cursorrules`, `.windsurfrules`, `.github/copilot-instructions.md` kini identik dengan `AGENTS.md` (bagian "Proyek Opini Portal" ikut direplikasi).
- Pengujian: `spec/i18n_spec.rb`, `spec/lib/constants/settings/user_experience_spec.rb`, `spec/services/opini`, `spec/requests/pages_spec.rb`, `spec/requests/stories/tagged_articles_spec.rb` lulus; HTTP 200 di `/`, `/t/opini`, `/about`, `/code-of-conduct`, `/terms`, `/privacy`, `/contact`.

## F6 — Staging Coolify (sebagian, 6 Des 2026)
- URL: `https://opini-staging.168.110.210.173.sslip.io` (sslip.io + Let's Encrypt sejak 7 Des 2026; DNS tidak diubah).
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
- Sisa terkait produksi (bukan blocker staging): URL publik R2 (butuh domain). SMTP Brevo sudah aktif 7 Des 2026 malam WIB.

### F6 — HTTPS, backup, uji R2 (7 Des 2026, disetujui user)
- **HTTPS**: domain service `web` di Coolify diubah ke `https://opini-staging.168.110.210.173.sslip.io`; env `APP_PROTOCOL=https://`,
  `FORCE_SSL_IN_RAILS=true`, `CARRIERWAVE_ASSET_HOST=https://.../storage` (env lain tetap; `RAILS_ASSUME_SSL=false`). Traefik menerbitkan
  sertifikat Let's Encrypt (issuer `Let's Encrypt YR2`, berlaku sampai 7 Mar 2027, perpanjang otomatis) pada deploy pertama, tanpa
  rate-limit. Verifikasi: `curl --resolve` ke IP: `/` 200 (`<title>DikabarinAja`, canonical/og:url https), `/report-abuse` 200, http → 302 → https,
  HSTS aktif, `SSL certificate verify ok`, GET `/users/sign_up?state=email_signup` + POST `/users` (CSRF + cookie jar) → 302 ke `/`, cookie sesi `Secure`,
  `/dashboard` 200 setelah login. `/up` internal tetap 200 (dikecualikan dari redirect SSL).
- **Backup Postgres**: service compose `backup` (`deploy/backup/`), `pg_dump -Fc` harian 02:00 WIB ke `s3://<bucket>/backups/postgres/`, retensi 14 hari,
  validasi `pg_restore --list` + cocokkan ukuran di R2. Task Coolify nonaktif: `backup-run`, `backup-list`, `backup-restore-test`. Uji: dump 621.667 byte
  (0,6 MB) terunggah dan terverifikasi; restore ke DB sementara sukses (users 5, articles 6, comments 0, tags 28, pages 5; DB sementara dihapus); retensi diuji
  dengan `prune` retensi 0 hari (objek terhapus), lalu backup dibuat ulang. Jadwal loop terkonfirmasi (PID 1 `backup.sh loop` tidur sampai 19:00 UTC).
  **Risiko**: backup dan gambar berbagi bucket; jangan aktifkan akses publik bucket sebelum backup dipindah ke bucket privat (`BACKUP_BUCKET`).
- **Uji R2**: akun uji `uji_f6` (uji-f6@example.com; kata sandi hanya di box, `/workspace/opini-portal-secrets/uji-f6-akun.txt`), unggah PNG 118 KB lewat `POST /image_uploads` → URL
  `https://.../storage/uploads/articles/<id>.png` (200, `image/png`, `Cache-Control: public, max-age=31536000, immutable`, byte identik); draf artikel
  "Uji F6: cover R2 (draft)" memakai gambar itu. Setelah redeploy gambar tetap 200 dan identik (objek ada di R2, bukan di volume).
  Akun dan draf uji dibiarkan di staging (hapus lewat Admin bila mengganggu).
- **GET /users**: peramban (Accept `text/html`) diarahkan 302 ke `/enter?state=new-user`; klien non-HTML tetap mendapat JSON API internal.
  Inti: 1 route di `config/routes.rb` (komentar "Opini Portal (F6)") + spec `spec/requests/opini/users_index_redirect_spec.rb`.
- **Catatan keamanan staging**: cookie sesi memakai `Domain=.sslip.io` (public suffix list Forem tidak memuat sslip.io), jadi dibagi ke semua subdomain
  sslip.io. Hilang otomatis dengan domain final. Tidak dipatch (menyentuh 3 titik inti: `session_store.rb`, `application_controller.rb`, `set_cookie_domain.rb`).
- **URL publik R2 produksi**: tidak diubah. Opsi: `r2.dev` (uji coba, dibatasi laju) vs domain kustom (butuh DNS/domain final; disarankan). Lihat `deploy/coolify/README.md`.
- **SMTP Brevo**: sudah aktif (lihat bagian khusus di bawah).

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

## F4 — Profil penulis & form tulis (dikerjakan 6 Des 2026; belum di-commit/deploy)

Flag baru (Admin > Feature Flags; mati secara bawaan; `opini:setup` menyalakannya hanya bila flag belum pernah ada, kecuali ENV `OPINI_EDITOR_ENABLED=false` / `OPINI_PROFILE_ENABLED=false`; compose staging meneruskan keduanya, default true): `opini_editor`, `opini_profile`. Flag mati = editor/profil bawaan Forem utuh.

Migrasi (nullable, tanpa default, tanpa backfill): `20261206140000_add_main_image_caption_to_articles` (`articles.main_image_caption` string) dan `20261206140100_add_curator_note_to_articles` (`articles.curator_note` text). `db/schema.rb` hanya berubah 3 baris. Tidak ada indeks baru.

Perilaku:
- **Judul halaman (A1)**: akar masalah `yield(:title)` bernilai `""` (bukan nil), jadi fallback `title || community_name` tak pernah jalan. Diperbaiki di layout dengan `.presence`, berlaku untuk semua halaman tanpa `title`.
- **Cover (B)**: `main_image_caption` (teks polos, maks 200, HTML dibuang) tampil sebagai `<figure>/<figcaption>` di halaman baca (flag `opini_article`). `curator_note` (maks 500) tidak pernah di JSON publik/API/feed; hanya dikirim ke editor penulis (lewat `data-opini-editor`, bukan `data-article`) dan dibaca admin di Admin > Content Manager > Artikel (detail).
- **Editor (C)**: Jika `opini_editor` aktif, `_v2_form` menambah `data-opini-editor` (kanal dari `Tag#pretty_name`, batas, label Indonesia, nilai artikel). Komponen di `app/javascript/article-form/opini/*`. Kanal utama = tag pertama; tag tambahan maks 3; kanal wajib hanya saat terbit (draf boleh tanpa). Lead = kolom `description` (input diisi hanya bila lead ditulis penulis, bukan hasil otomatis). Status draf memakai penyimpanan lokal bawaan (localStorage), tidak ada auto-save server baru. Validasi server: `Opini::ArticleEditorFields` (hanya `published` + `full_post` + bukan feed import, dan artikel baru / status terbit berubah / tag berubah).
- **Profil (D)**: `Opini::AuthorProfile`, concern `Opini::ProfileRendering`, view `opini/profile/*`. Tab lewat `?filter=terbit|pilihan|tentang` (bukan `?tab=`, karena `tab` tidak ada di `safe_params_list.vcl` dan akan dibuang Fastly); paginasi `?page=`. TTL edge 60 detik. `?view=comments` tetap tampilan bawaan. Pinned articles bawaan dan lencana (badge) belum dipakai di v1.

Perubahan pada kode inti F4 (berkas, tujuan, dampak merge):
1. `app/views/layouts/application.html.erb`: `yield(:title).presence` (1 baris). Konflik kecil bila baris itu berubah.
2. `app/views/articles/show.html.erb`: alt cover memakai i18n (1 baris); cabang `elsif opini_article && main_image` merender `opini/articles/cover` (2 baris); render `opini/articles/header_follow` di blok penulis (1 baris).
3. `app/views/articles/_v2_form.html.erb`: blok `data-opini-editor` (3 baris, hanya bila flag aktif).
4. `app/views/admin/articles/show.html.erb`: 1 baris render catatan kurator.
5. `app/models/article.rb`: `include Opini::ArticleEditorFields` (1 baris).
6. `app/services/articles/attributes.rb` (+2 atribut) dan `app/controllers/articles_controller.rb` (+1 baris param) agar caption/catatan tersimpan lewat jalur bawaan.
7. `app/controllers/stories_controller.rb`: `include Opini::ProfileRendering` + `return render_opini_profile if opini_profile?` (2 baris).
8. JS editor (risiko konflik tertinggi bila upstream mengubah editor): `articleForm.jsx`, `components/{Form,Meta,Header,Tabs,PageTitle,EditorActions,Options,TagsField,ErrorList}.jsx`, `actions.js` (1 baris), `packs/articleForm.jsx` (2 baris). Semua cabang Opini bergantung pada prop `opini` (null bila flag mati). Perubahan perilaku untuk editor bawaan: `ErrorList` menampilkan pesan `base` berupa larik satu per baris.
9. `app/assets/stylesheets/views.scss`: 3 `@import` (`opini/editor`, `opini/profile`). `docker-compose.coolify-staging.yml`: 2 ENV.
10. Spec lama yang memanggil `Opini::Setup.call` (`home_spec`, `queries_spec`) kini mematikan `:opini_editor` karena setup menyalakannya dan spec itu membuat artikel tanpa kanal.

Berkas baru: `app/services/opini/{editor,author_profile}.rb`, `app/models/concerns/opini/article_editor_fields.rb`, `app/controllers/concerns/opini/profile_rendering.rb`, `app/helpers/opini/profile_helper.rb`, `app/views/opini/profile/*`, `app/views/opini/articles/{_cover,_header_follow}.html.erb` (partial `_share` kini menerima `url`/`whatsapp_url`/`heading`/placement `profile`), `app/views/opini/admin/_curator_note.html.erb`, `app/assets/stylesheets/opini/{_editor,_profile}.scss`, `app/javascript/article-form/opini/*` (+ tes), locale `views.opini.{editor,profile,admin}` dan `article.cover_alt` di 4 bahasa, spec `spec/requests/opini/{title,editor,profile}_spec.rb`, `spec/models/opini/article_editor_fields_spec.rb`. Data contoh dev: `bin/rails opini:demo` (idempoten; mengisi bio 3 penulis, sorotan, keterangan cover, 1 draf dengan catatan kurator).

Catatan/risiko F4:
- Penghapusan tag kanal oleh moderator lewat tag adjustment sengaja dikecualikan dari validasi kanal (keputusan sementara; lihat pertanyaan ke user).
- API publik (`/api/articles` POST) dan impor lain juga terkena kewajiban kanal bila `opini_editor` aktif (kecuali status post dan impor feed).
- Profil opini masih menjalankan query stories/komentar bawaan sebelum cabang render (dibuang); cukup murah karena edge cache.
- Teks bawaan Inggris di editor yang belum dilokalkan (hanya saat flag aktif): isi modal Opsi Lanjutan (jadwal, seri, canonical), modal AI, "Top tags", modal "unsaved changes".

## F5 — Kurasi dan moderasi

- [Panduan Moderasi](panduan-moderasi.md) memetakan spesifikasi bagian 3 ke izin dan alur Forem serta mencatat kesenjangan beta. Isi lima halaman tata kelola masih DRAFT F1.
- `opini:setup` menambahkan tautan footer `/report-abuse` saat belum tersedia. Tautan Pedoman Komunitas dan Kontak Pengaduan berasal dari F1. Setup melaporkan status pengaturan undangan, status akun baru, batas komentar, kata pemicu, konfigurasi kontak, dan halaman tata kelola. Admin menetapkan kebijakan keamanan.
- `Opini::Moderation` memakai `ArticlePolicy#moderate?` dan `#elevated_user?`, bersama peran tag bawaan yang diperiksa langsung untuk kanal artikel. Catatan tampil sebagai teks biasa pada panel/halaman moderator di luar cache bersama. Content Manager memakai tampilan F4.
- `Opini::Moderators` memakai layanan penugasan tag bawaan. Task `opini:moderators[username,kanal]` atau `opini:moderators[username,kanal,hapus]` memeriksa pengguna dan kanal, mengunci perubahan per pengguna, dan dapat diulang.
- Partial `app/views/opini/articles/_comment_guidelines.html.erb` tampil di atas area komentar ketika komentar tersedia dan `opini_article` aktif. Gaya memakai token warna dan ukuran halaman baca. F5 tidak menambah flag, ENV, atau migrasi.
- Audit i18n mencakup formulir laporan, menu server artikel/komentar, panel dan Pusat Moderasi, banner diskusi terkunci, serta pemberitahuan penangguhan pada dasbor. Status artikel batal terbit dan komentar tersembunyi sudah memiliki teks Indonesia. Aksi tersebut tidak mengirim pemberitahuan otomatis kepada penulis di alur yang ditinjau. Sisa bahasa Inggris pada markup komentar dinamis, judul iframe, dan pesan tepi di pack moderasi dicatat untuk tindak lanjut.
- F7 mencakup antrean pra-terbit dan Perlu Revisi. Batas lain untuk beta meliputi antrean prioritas komentar, aksi komentar menurut peran, dan status akun tanpa penjadwalan pemulihan. Pencarian artikel moderasi bawaan masih berdasarkan slug, yang dapat bertabrakan antar penulis. Catatan mengikuti izin artikel yang dimuat.
- RSpec berbasis database tertahan saat memuat suite karena `PG::ConnectionBad`. Sandbox sesi menolak pembuatan atau pengikatan socket untuk layanan lokal. Verifikasi tampilan pada server dev juga tertahan.
- Verifikasi lokal F5 yang lulus meliputi Jest (39 tes dalam 5 suite), RSpec i18n (4 contoh), RuboCop (10 berkas), ERB Lint (14 berkas), dan `yarn build`. Suite gabungan RSpec berhenti dengan 23 galat pemuatan dan 0 contoh dijalankan. `yarn lint:frontend` berhenti saat memuat konfigurasi `eslint-config-preact` karena properti `__esModule`. Pemeriksaan JS terarah tanpa konfigurasi itu lulus.

## F5b — Moderator kanal: hide komentar dan kunci diskusi

Keputusan user: tag moderator kanal resmi boleh menyembunyikan/memunculkan komentar dan mengunci/membuka kunci diskusi pada artikel kanalnya saja. Flag baru `opini_channel_mod` (mati = perilaku upstream 100%). Aturan dan operasi: [Panduan Moderasi](panduan-moderasi.md).

- Layanan baru `Opini::ChannelModeration` (`FLAG`, `enabled?`, `allowed?(user, article)`, `channels_for`). `Opini::Moderation.channel_moderator?` kini memakai `channels_for` (aturan kanal tunggal). Keputusan: cukup salah satu tag kanal resmi artikel (konsisten dengan catatan kurator F5); artikel tanpa kanal resmi tidak bisa dimoderasi; `trusted` saja tidak cukup; peran dibaca langsung dari DB (`moderator_for_tags_not_cached`).
- Perubahan kode inti (semua berkomentar "Fork Opini Portal (F5b)"; dampak merge = konflik kecil bila upstream mengubah metode yang sama):
  - `app/policies/comment_policy.rb`: `hide?` (`unhide?` alias) + helper privat; komentar akun staf tetap tidak bisa disembunyikan.
  - `app/policies/article_policy.rb`: alias `discussion_lock_confirm?`/`discussion_unlock_confirm?` diganti metode `destroy? || ChannelModeration.allowed?`.
  - `app/policies/discussion_lock_policy.rb`: `create?`/`destroy?` dipisah, tambah moderator kanal (`!spam_or_suspended?` dipertahankan).
  - `app/controllers/discussion_locks_controller.rb`: redirect lewat `redirect_path_after_change` (`/manage` bila `policy(article).manage?`, selain itu ke artikel).
  - `app/views/moderations/actions_panel.html.erb`: render partial baru `opini/moderation/_discussion_lock` (viewer dikirim sebagai local). Tombol tampil hanya bila `allowed?`; tidak ditampilkan khusus bagi penulis/admin (panel moderasi tidak terbuka untuk penulis, admin sudah punya Kelola Artikel).
  - `app/views/comments/_comment_header.html.erb`: atribut `data-channel-tags` pada item hide-button (hanya bila flag aktif dan commentable punya kanal resmi; bergantung pada artikel, bukan pengguna). Catatan: cache fragmen komentar (`_full_comment_area`) tidak memasukkan flag/tag artikel ke kuncinya, sehingga atribut dapat basi sampai komentar disentuh. Hanya kosmetik; server tetap memeriksa izin.
  - `app/assets/javascripts/initializers/initializeBaseUserData.js` (`addRelevantButtonsToComments`): item hide tampil juga bila `user.moderator_for_tags` beririsan dengan `data-channel-tags`. Berkas sprockets lama tanpa suite Jest; tidak ada tes JS baru. Aset: `yarn build` tidak berubah karena berkas ini bukan bundel esbuild.
- Keputusan hasil review: (a) membuka kunci mengikuti aturan upstream (pengunci, admin) ditambah moderator kanal; penulis artikel tidak dapat membuka kunci yang dibuat moderator (diuji). (b) Pengunci tetap dapat membuka kuncinya sendiri meski perannya sudah dicabut (perilaku upstream `user_author?`); pencabutan peran langsung berlaku untuk hide/unhide dan kunci baru. (c) Moderator kanal dapat hide/unhide komentar siapa pun di artikel kanalnya, kecuali akun staf. (d) Redirect tetap `/manage` bila flag mati atau pengguna bukan moderator kanal.
- i18n: `views.opini.moderation.discussion_lock.*` di `config/locales/views/opini/{id,en,fr,pt}.yml`.
- Setup/ENV: `opini:setup` menyalakan flag hanya bila belum pernah ada; `OPINI_CHANNEL_MOD_ENABLED=false` melewatinya. `docker-compose.coolify-staging.yml` meneruskan `OPINI_CHANNEL_MOD_ENABLED` (default `true`). Tanpa migrasi.
- Tes baru: `spec/services/opini/channel_moderation_spec.rb`, `spec/requests/opini/channel_moderation_spec.rb`; `spec/services/opini/setup_spec.rb` ditambah flag.
- Belum di-deploy/commit. Setelah deploy, jalankan `opini:setup` agar flag menyala di staging.

## F7a — Antrean tinjauan: fondasi

Dikerjakan 7 Des 2026 (lokal, belum di-commit/deploy). Desain: [opini-f7-plan.md](opini-f7-plan.md) (bag. 11 = keputusan user + penyimpangan F7a). Tanpa UI web, tanpa notifikasi/email (F7b/F7c). **Flag `opini_review` mati secara bawaan**; flag mati = alur terbit upstream 100% (diuji).

Cara pakai (staging, setelah deploy + migrasi):
- `bin/rails opini:review:status` — status flag, jumlah review per state, jumlah penulis lulus.
- `bin/rails "opini:review:grandfather[1]"` — beri status lulus ke penulis dengan ≥ 1 artikel `full_post` terbit (keputusan user Q4; jalankan **sebelum** `enable`). Akun spam/suspended dilewati.
- `bin/rails opini:review:enable` / `opini:review:disable`; `bin/rails "opini:review:trust[username]"` / `"opini:review:untrust[username]"`.
- ENV `OPINI_REVIEW_ENABLED=false` = sakelar darurat (gerbang nonaktif walau flag nyala). Compose staging meneruskannya dengan default `true`; yang menentukan tetap flag DB. `opini:setup` **tidak** menyalakan flag ini, hanya mencetak statusnya.
- Aksi peninjau sementara lewat console (UI di F7b): `Opini::Review::Approve.call(reviewer, article, digest:, feature: false)`, `RequestRevision.call(reviewer, article, reason_codes:, note:, internal_note:, digest:)`, `Reject.call(...)`, `Withdraw.call(author, article)`, `ReturnToDraft.call(reviewer, article, reason_codes:, note:, revoke_trust:)`. Semua mengembalikan `Opini::Review::Result` (`success?`, `code`, `message`).

Migrasi (dua tabel baru, tanpa ALTER `articles`/`users`, tanpa backfill):
- `20261207130000_create_article_reviews` — `article_reviews` (article_id unik FK cascade, author_id FK users cascade, state, round default 1, channel, requested_published_at, submitted_at not null, reviewer_id FK users nullify, reviewed_at, content_digest, timestamps). Indeks: parsial `submitted_at WHERE state='menunggu_tinjauan'`, `(author_id, state)`, `(channel, state)`, `reviewer_id`.
- `20261207130100_create_article_review_events` — `article_review_events` (article_review_id FK nullify, article_id FK cascade not null, actor_id FK users nullify, kind, round, reason_codes string[] default [] not null, note, internal_note, created_at). Indeks `(article_id, created_at)`, `(actor_id, kind, created_at)`, `article_review_id`.
- `db/schema.rb` dirapikan manual agar hanya berisi dua tabel + 6 FK + versi (dump lokal juga mengubah urutan indeks tabel lain; tidak ikut).
- Rollback: `strong_migrations` memblokir `drop_table` saat `db:rollback`; matikan flag dulu (cukup sebagai pemutus), drop manual bila benar-benar perlu.

Berkas baru:
- Model: `app/models/opini/{article_review,article_review_event}.rb` (event append-only: `readonly?` setelah tersimpan).
- Gerbang: `app/models/concerns/opini/article_review_gate.rb`.
- Layanan: `app/services/opini/review.rb` (`enabled?`, `exempt?`, `reviewer?`, `can_review?`, `status_for`, `digest`, `role_names`, konstanta), `app/services/opini/review/{reasons,submit,guard,feedback_decision,approve,request_revision,reject,withdraw,return_to_draft,trust,status}.rb`.
- Rake `lib/tasks/opini_review.rake`. Locale `config/locales/opini/review/{id,en,fr,pt}.yml` (kunci `opini.review.errors.*`, `opini.review.reasons.*`).
- Spec: `spec/models/opini/{article_review,article_review_event,article_review_gate}_spec.rb`, `spec/services/opini/review_spec.rb`, `spec/services/opini/review/{approve,decisions,trust}_spec.rb`, `spec/requests/opini/review_publish_spec.rb`, `spec/tasks/opini_review_spec.rb`, helper `spec/support/opini/review_helpers.rb`.

Kode inti Forem yang disentuh (semua berkomentar "Fork Opini Portal (F7)"):
1. `app/models/article.rb` baris 15: `include Opini::ArticleReviewGate`; baris 350: `before_validation :opini_review_gate`, tepat setelah `before_validation :evaluate_markdown, :create_slug, :set_published_date`. Dampak merge: konflik kecil bila upstream mengubah deretan include/callback di situ; posisi callback **wajib** tetap setelah `set_published_date`.
2. `app/models/role.rb`: `opini_trusted_writer` ditambahkan ke `Role::ROLES` (Role memvalidasi `name` terhadap daftar ini; tanpa itu `add_role` gagal). Ikut diubah `spec/models/role_spec.rb` (daftar peran yang diharapkan). Label peran di admin memakai fallback bawaan (nama peran), belum diberi terjemahan.
3. `app/models/concerns/opini/article_editor_fields.rb` (milik fork): kanal resmi tetap wajib untuk artikel yang ditahan gerbang (bila `opini_editor` nyala), supaya persetujuan tidak gagal validasi kanal.
4. `app/services/opini/setup.rb` (milik fork): `report_review_flag` (hanya laporan). `docker-compose.coolify-staging.yml`: ENV `OPINI_REVIEW_ENABLED`.
Tidak diubah: `Articles::Creator/Updater/Unpublish`, `Articles::PublishWorker`, `ArticlePolicy`, controller, serializer API.

Keputusan F7a (dapat dibalik):
- **Pencatatan review di `after_save`** (transaksi yang sama dengan simpan artikel), bukan after_commit: baris review dan artikel konsisten (ikut batal bila simpan gagal), idempoten (`find_or_initialize_by` + lock). Efek samping luar (notifikasi/email F7b) nanti wajib di after_commit.
- **Menekan Terbitkan lagi saat masih menunggu**: hanya `content_digest`, kanal, dan `requested_published_at` diperbarui; **tanpa event baru** dan `submitted_at` tetap (antrean tidak bisa dilompati, SLA dihitung dari ajuan pertama). Ajuan ulang setelah Perlu Revisi: putaran +1, event `diajukan_ulang`, `submitted_at` baru.
- **Token digest** dibandingkan dengan digest artikel *saat ini* di DB (SHA256 judul + `\0` + body_markdown), bukan digest saat diajukan: penulis boleh menyunting saat menunggu; peninjau menyetujui versi yang ia baca.
- **Review terbuka mengalahkan pengecualian**: bila artikel punya review `menunggu_tinjauan`/`perlu_revisi`/`ditolak`, pengecualian "pernah terbit" dan "penulis lulus" tidak berlaku (artikel yang dikembalikan ke draf wajib ditinjau ulang). Peran staf (admin/super_admin/super_moderator/trusted/tag_moderator) tetap lolos.
- `ditolak` → `errors.add(:base, …)` di `before_validation` membuat record invalid (Rails mengosongkan errors sebelum callback validasi; diuji model, web 422, API 422).
- "Pernah terbit" dihitung dari nilai DB (`published_at_in_database` lampau dan `published_in_database` atau `nth_published_by_author_in_database > 0`), karena `set_published_date` sudah mengisi `published_at` sebelum gerbang.
- `Approve` membungkus `Articles::Updater` dalam transaksi bersama perubahan review; setelah Updater dicek `article.published` benar-benar true (front matter `published: false` yang ditulis penulis saat menunggu akan menang → galat `publish_failed`, review tetap menunggu). `RateLimitChecker::LimitReached` → `rate_limited`. `feature: true` → `article.update!(featured: true)` (sama dengan `admin_featured_toggle`).
- `ReturnToDraft`: putaran tidak naik (putaran = jumlah ajuan); `revoke_trust` hanya untuk staf (admin/super_admin/super_moderator), moderator kanal → `forbidden`.
- Event `trust_*` butuh `article_id`: dicatat pada artikel terbaru penulis; bila penulis belum punya artikel, event dilewati (peran tetap diberikan/dicabut).
- Graduasi: ≥ 3 review `disetujui`, tanpa `ditolak` 90 hari (dari `article_reviews.reviewed_at`), bukan limited/warned/suspended/spam/comment_suspended, akun ≥ 24 jam (`users.created_at`).
- Service aksi tidak memeriksa flag (data tetap konsisten); layar peninjau F7b akan 404 saat flag mati.
- API v1 `show` tidak punya kolom `published`; artikel yang ditahan terlihat dari `published_at: null` (respons tetap 201/200).

- **Tarik ajuan** (`Withdraw`): ajuan pertama yang belum pernah diputuskan → baris review dihapus (draf biasa). Bila artikel sudah pernah diputuskan (putaran > 1, atau ada event `perlu_revisi`/`dikembalikan_ke_draf`) → review kembali ke `perlu_revisi` (putaran tetap). Tanpa ini, artikel yang dikembalikan ke draf bisa terbit tanpa tinjauan lewat ajukan → tarik → terbit (temuan Important review F7a, kini ada tes regresi).
- Urutan kunci di semua aksi: `Article.lock` lalu review (sama dengan jalur simpan artikel → Submit), mencegah deadlock dan penimpaan oleh simpanan penulis yang berbarengan.
- `internal_note` > 2000 karakter → `Result` `note_too_long` (bukan exception). Kegagalan graduasi setelah persetujuan ter-commit dicatat di log, persetujuan tetap sukses.

Tes (7 Des 2026, PostgreSQL 17 lokal):
- Regresi gabungan: `bundle exec rspec spec/models/article_spec.rb spec/requests/api/v1/articles_spec.rb spec/requests/articles spec/requests/articles_manage_pins_spec.rb spec/requests/articles_spec.rb spec/workers/articles/publish_worker_spec.rb spec/services/articles/creator_spec.rb spec/services/articles/updater_spec.rb spec/services/opini spec/requests/opini spec/models/opini spec/i18n_spec.rb spec/policies spec/models/role_spec.rb spec/tasks/opini_review_spec.rb` → **1.898 contoh, 0 gagal** (sebelum perbaikan hasil review).
- Setelah perbaikan review: spec F7a (`spec/services/opini/review/ spec/services/opini/review_spec.rb spec/models/opini spec/requests/opini/review_publish_spec.rb spec/tasks/opini_review_spec.rb`) → 137 contoh, 0 gagal; `spec/i18n_spec.rb spec/services/opini/setup_spec.rb spec/models/role_spec.rb` → 69 contoh, 0 gagal.
- Uji mutasi: tanpa baris callback gerbang, 7 dari 10 contoh `review_publish_spec` gagal (3 sisanya kasus yang memang lolos: admin, flag mati, penulis lulus).
- RuboCop berkas baru/diubah: bersih. `app/models/article.rb` (56 offense) dan `spec/models/role_spec.rb:11` (panjang baris) sudah ada di upstream; baris F7 bersih. Tanpa ERB/JS baru; `yarn build` lulus.

Sisa temuan Minor review (belum dikerjakan, untuk F7b/F7c):
- Digest hanya judul + isi; cover, lead, tag, keterangan cover yang diganti saat menunggu tidak terdeteksi. Putuskan sebelum layar peninjau F7b.
- Approve untuk artikel yang pernah tayang (dikembalikan ke draf): `Updater` membuang `published_at`, jadi jadwal masa depan pilihan penulis diabaikan (terbit dengan tanggal lama).
- Artikel v1 (front matter `published: true`) berstatus `ditolak` membuat setiap simpan berikutnya gagal, termasuk simpan sistem (terima undangan co-author, tag adjustment).
- Admin/co-author yang menekan Terbitkan pada draf orang lain: event `diajukan` tercatat atas nama penulis.

Risiko/catatan:
- Draf yang ditahan belum diperiksa spam handler sampai disetujui (sesuai rencana bag. 6.5).
- Editor v1: body tetap berisi `published: true` selama menunggu; menyimpan ulang = "tekan terbit lagi" (tanpa event baru).
- Objek Article yang pernah dipasangi `opini_review_bypass` tetap membawanya di memori; `Approve` mengosongkannya di `ensure`.
- `Articles::DeadlockRetry` di dalam transaksi luar `Approve` tidak dapat mengulang dengan bersih (deadlock langka; peninjau cukup mengulang aksi).
- Penulis lulus yang terkena `limited`/`warned`/penolakan ≤ 30 hari kembali masuk antrean tanpa pencabutan peran otomatis (pencabutan otomatis atas sanksi: F7c).

## F7b

Antrean `/mod/tinjauan`, alur penulis, dan pemberitahuan keputusan tersedia di balik `opini_review`. Panduan peran, keputusan, tenggat, dan task ada di [Panduan Moderasi](panduan-moderasi.md#peninjauan-pra-terbit-f7). Tidak ada migrasi tambahan.

### Berkas baru

- Peninjau: `app/controllers/opini/reviews_controller.rb`, `app/helpers/opini/review_helper.rb`, `app/services/opini/review/queue.rb`, `app/views/opini/reviews/{index,show}.html.erb`, serta partial `app/views/opini/review/{_queue_table,_history_table,_mod_link}.html.erb`.
- Penulis: `app/services/opini/review/author_payload.rb`, `app/javascript/article-form/opini/{ReviewBanner.jsx,reviewState.js}`, partial `app/views/opini/review/{_status_badge,_preview_banner}.html.erb`, dan `app/assets/stylesheets/opini/_review.scss`.
- Pemberitahuan: `app/services/opini/review/notifier.rb`, `app/workers/opini/review_notify_worker.rb`, `app/mailers/opini/review_mailer.rb`, partial `app/views/opini/review/_notification.html.erb`, dan templat HTML/teks di `app/views/mailers/opini/review_mailer/`.
- Bahasa dan tes: `config/locales/opini/review/ui.{id,en,fr,pt}.yml`, spec request `spec/requests/opini/{reviews,review_author,review_notifications}_spec.rb`, spec layanan `spec/services/opini/review/{author_payload,notifier}_spec.rb`, spec mailer dan worker di direktori `spec/{mailers,workers}/opini/`, dan Jest `app/javascript/article-form/opini/__tests__/{ReviewBanner,EditorActionsReview}.test.jsx`.

### Titik perubahan Forem

| Berkas dan baris awal | Tujuan dan dampak |
| --- | --- |
| `config/routes.rb:564` | Rute antrean dan aksi POST mendahului `/mod/:tag`. Pertahankan urutan saat merge. |
| `app/controllers/dashboards_controller.rb:62` | Preload tinjauan saat flag aktif untuk mencegah N+1. Konflik mungkin terjadi bila upstream mengubah konstruksi koleksi dasbor. |
| `app/views/dashboards/_dashboard_article_row.html.erb:38` | Sisipkan lencana status draf pada baris dasbor. |
| `app/views/articles/show.html.erb:94` | Sisipkan banner pemilik di jalur draf `private, no-store`. Pertahankan kondisi ini saat merge karena jalur artikel terbit memakai cache edge. Dua koreksi format ERB mempertahankan markup dan nilai kunci cache. |
| `app/views/moderations/index.html.erb:7` | Sisipkan tautan dan jumlah ajuan yang boleh ditinjau. |
| `app/views/notifications/_article.html.erb:3` | Render keputusan dengan ikon Tim kurasi yang netral. Pertahankan cabang khusus aksi F7 saat merge renderer upstream. |
| `app/views/articles/_v2_form.html.erb:66` | Kirim payload tinjauan milik penulis sesuai flag F7 dan bidang tambahan sesuai flag F4. Format Ruby/ERB yang sudah ada juga dirapikan untuk lint. |
| `app/javascript/article-form/articleForm.jsx:187`, `app/javascript/article-form/components/Form.jsx:29`, `app/javascript/article-form/components/EditorActions.jsx:96` | Pisahkan data tinjauan dari bidang F4, pasang banner di area gulir, dan ubah tombol utama editor v2. Ketiga komponen ikut bundel esbuild editor. |
| `app/assets/stylesheets/views.scss:23` | Impor satu partial Sass berisi tata letak responsif dan warna tenggat Crayons. |
| `config/locales/views/admin/{id,en,fr,pt}.yml` | Label peran `opini_trusted_writer` untuk daftar peran admin. |

### Keputusan dan risiko

- Izin controller diperiksa eksplisit untuk setiap aksi. Keputusan web wajib membawa digest dan layanan mengulang pemeriksaan izin serta digest pada artikel yang dikunci. Token ini mencakup judul, isi, cover, deskripsi, dan tag berurutan stabil. Ajuan yang tersimpan memakai digest lama F7a dapat tampil sebagai sudah diedit sampai ada ajuan yang memperbarui digest.
- Riwayat antrean mengecualikan tulisan sendiri dan tulisan bersama. Keputusan peninjau memakai CSRF Forem. Catatan diperlakukan sebagai teks, isi pratinjau memakai allowlist HTML Rails, dan nama maupun catatan internal peninjau hanya muncul di detail berizin.
- In-app dan surel masuk lewat worker setelah commit. Notifikasi status menggantikan status lama dan worker mengabaikan event yang telah disusul. Graduasi memakai aksi `OpiniReviewTrust` tersendiri agar pemberitahuan kelulusan dapat tampil bersamaan dengan persetujuan. Antrean surel dan transaksi basis data memakai sistem terpisah, sehingga kegagalan proses tepat di antara keduanya masih dapat memicu pengiriman ulang. Status terjadwal mengarahkan penulis ke editor.
- Setelah penarikan ajuan, konfirmasi ajuan yang sudah terkirim masih dapat terlihat di riwayat notifikasi. Editor dan antrean menampilkan status terkini.
- Editor Markdown v1 memakai tombol Simpan bawaan dan front matter. Pembatasan terbit tetap dijalankan server. F7c menyusul untuk tab laporan, ringkasan moderator harian, dan pencabutan status secara otomatis.

### Verifikasi

- `npx jest app/javascript/article-form` menghasilkan 24 suite lulus dan 3 gagal (`Title`, `ArticleCoverImage`, `Options`), dengan 177 tes lulus dan 29 gagal sesuai baseline yang dilaporkan pengguna.
- `yarn build` lulus. `views.scss` juga berhasil dikompilasi dengan SassC.
- `bundle exec rubocop --cache false` memeriksa 27 berkas. Tersisa 3 offense yang sudah ada pada baris di luar perubahan F7b (`dashboards_controller.rb:52,64` dan `routes.rb:533`). `bundle exec erb_lint` lulus untuk 23 berkas. Struktur YAML tinjauan dan label admin diperiksa di keempat locale.
- RSpec awal sebelum penyelesaian F7b dilaporkan pengguna 333 contoh, 0 gagal. RSpec sesudah perbaikan dijalankan pengguna. Cakupan baru meliputi digest wajib, privasi payload dan riwayat, sanitasi pratinjau, penyaringan flag pada notifikasi, urutan dan pengulangan job, serta tautan surel untuk jadwal terbit.

## F7c

Tab **Dilaporkan**, ringkasan harian 08.00 WIB, status API milik penulis, dan perbaikan jadwal ajuan ulang tersedia di balik `Opini::Review.enabled?`. Panduan penggunaan ada di [Panduan Moderasi](panduan-moderasi.md#dilaporkan).

### Berkas dan dampak merge

- Berkas baru meliputi `app/services/opini/review/reported.rb`, `app/workers/opini/review_digest_worker.rb`, `app/views/opini/reviews/report.html.erb`, `app/views/opini/review/_reported_table.html.erb`, serta templat `ringkasan_harian.{html,text}.erb` di `app/views/mailers/opini/review_mailer/`. Spec baru ada di `spec/requests/opini/{reported_reviews,review_api}_spec.rb`, `spec/services/opini/review/reported_spec.rb`, dan `spec/workers/opini/review_digest_worker_spec.rb`. Spec persetujuan, editor, mailer, dan RSwag ikut diperluas.
- Ekstensi F7 memperluas controller dan antrean Opini, model peristiwa, `Approve`, `ReturnToDraft`, `Notifier`, `ReviewMailer`, payload editor, locale `id/en/fr/pt`, dan task `opini:review:digest`. Templat Perlu revisi menangani pemberitahuan pengembalian dengan teks tersendiri.

| Berkas inti dan baris | Tujuan dan dampak |
| --- | --- |
| `config/routes.rb:576` | Rute detail laporan dan aksi POST harus mendahului rute moderator yang umum. |
| `config/schedule.yml:252` | Entri Sidekiq Cron dengan zona `Asia/Jakarta`. Gem 1.12.0 membaca `config/schedule.yml` lewat `sidekiq/cron/schedule_loader` saat startup dan Fugit mengenali zona. |
| `app/controllers/concerns/api/articles_controller.rb:188,312`, `app/views/api/{v0,v1}/articles/me.json.jbuilder:13` | Flag menentukan serializer dan preload tinjauan. Saat aktif, Jbuilder menambah satu kolom string. Saat mati, syarat dan payload jalur native tetap berlaku. Periksa kembali kedua templat jika upstream mengganti serializer. |
| `app/services/articles/updater.rb:72,81`, `app/models/article.rb:1993` | Teruskan jadwal pada ajuan ulang yang masih ditinjau dan saat persetujuannya. Validasi tanggal tetap berlaku untuk editor biasa. Metadata jadwal v1 diselaraskan oleh layanan persetujuan agar edit selanjutnya tetap bisa disimpan. Periksa urutan evaluasi Markdown, gerbang, dan validasi saat merge. |
| `app/views/articles/_v2_form.html.erb:64` | Payload editor memperlihatkan jadwal ajuan ulang dan membuka pemilih jadwal untuk draf yang dulu tayang. Bundel JS editor memakai payload tanggal yang sama. |
| `spec/requests/api/v1/docs/articles_spec.rb:390`, `swagger/v1/api_v1.json` | Kontrak opsional `review_status` untuk empat URL `/me`. |

### Keputusan dan risiko

- Prioritaskan `reported_type: Article` dan `reported_id`. Pada laporan lama tanpa relasi, cocokkan path relatif utuh atau URL kanonik portal dengan path artikel. Jika ada ID pelanggar, ID harus cocok dengan penulis. Laporan profil/komentar dan URL eksternal dikecualikan.
- `laporan_ditinjau` menulis riwayat di tabel peristiwa F7a. Pengembalian ke draf juga menutup sinyal sebelumnya. Sinyal baru dihitung menurut waktu pembuatan laporan atau reaksi, dan saat artikel muncul kembali urutan memakai seluruh sinyal yang saat itu masih berlaku. Cakupan filter mengikuti tag resmi dan mengecualikan tulisan sendiri serta artikel dengan peninjau sebagai rekan penulis.
- Opsi cabut status lulus hanya tersedia bagi staf dalam aksi pengembalian. Pencabutan otomatis saat sanksi dan pengaman edit besar berada di luar lingkup F7c ini.
- Surel memeriksa kembali izin, konfirmasi alamat dan isi antrean saat dikirim. Retry setelah penjadwalan sebagian penerima dapat mengantrekan ringkasan ganda. Jalankan satu penjadwal saja.

### Deploy oleh orkestrator

1. Setelah regresi lulus, gunakan rilis staging dengan flag mati. Web staging menjalankan persiapan basis data otomatis saat boot lewat `AUTO_PREPARE_DB=true`. F7c memakai tabel F7a yang sudah ada.
2. Jalankan `bin/rails opini:setup`, lalu `bin/rails 'opini:review:grandfather[1]'` untuk menyiapkan penulis lama. Aktifkan dengan `bin/rails opini:review:enable`.
3. Periksa `opini_review_digest` di Sidekiq Cron dan antrean `low_priority`. Jika memakai penjadwal Coolify sebagai pengganti cron, jadwalkan `bin/rails opini:review:digest` pada 08.00 WIB (01.00 UTC).

### Verifikasi

- Reviewer terpisah memeriksa perbaikan jadwal kedaluwarsa dan sinkronisasi front matter v1. Regresi v1 dan v2 tersedia. Review akhir tidak menyisakan temuan Critical atau Important.
- `yarn build` lulus. `yarn jest --runInBand app/javascript/article-form/opini/__tests__` lulus dengan 5 suite dan 44 tes.
- `bundle exec erb_lint` lulus pada 8 templat. `bundle exec rubocop --cache false` memeriksa 28 berkas dan hanya menemukan 61 pelanggaran yang sama dengan HEAD. `git diff --check` lulus.
- Parser lokal memverifikasi cron dan kesesuaian keempat locale serta skema API. RSwag gagal saat boot PostgreSQL di sandbox, sehingga JSON OpenAPI diselaraskan dengan definisi spec dan masih perlu diregenerasi lewat `PATTERN='spec/requests/api/v1/docs/**/*_spec.rb' bundle exec rake rswag:specs:swaggerize` di lingkungan orkestrator.
- Ditambahkan 25 contoh RSpec. Orkestrator (7 Des 2026): 2 perbaikan kecil (`opini_reviews_path` di mailer diganti path tetap `/mod/tinjauan`; tes sinyal ulang men-set `published_at` ke masa lalu sebelum `freeze_time`). Regresi 2.437 contoh, 0 gagal. `rswag:specs:swaggerize` dijalankan ulang, JSON tidak berubah dibanding penyelarasan F7c.

```bash
bundle exec rspec spec/models/article_spec.rb spec/requests/articles* spec/requests/api/v1/articles* \
  spec/requests/api/v1/docs/articles_spec.rb spec/workers/articles/publish_worker_spec.rb \
  spec/services/articles spec/requests/notifications_spec.rb spec/requests/dashboards_spec.rb \
  spec/requests/moderations_spec.rb spec/requests/feedback_messages_spec.rb spec/services/opini \
  spec/requests/opini spec/models/opini spec/workers/opini spec/mailers/opini spec/tasks/opini_review_spec.rb \
  spec/i18n_spec.rb spec/policies
```

## F7d — Notifikasi lonceng ke peninjau (8 Des 2026; ter-deploy di staging, uji lulus)
Keluhan: admin tidak melihat notifikasi saat penulis mengajukan tulisan (notifikasi F7 hanya ke penulis).

**Berkas baru**: `app/services/opini/review/reviewer_notifier.rb`, `app/workers/opini/review_reviewer_notify_worker.rb`,
`app/views/opini/review/_reviewer_notification.html.erb`; spec: `spec/services/opini/review/reviewer_notifier_spec.rb`,
`spec/requests/opini/review_reviewer_notifications_spec.rb`, `spec/workers/opini/review_reviewer_notify_worker_spec.rb`.

**Berkas inti/F7 yang disentuh** (semua komentar "Fork Opini Portal (F7d)"):
- `app/views/notifications/_article.html.erb`: `opini_review_notification` ikut mencakup action baru + 1 cabang `elsif` yang merender partial peninjau.
- `app/services/opini/review/submit.rb`: +1 baris `ReviewerNotifier.enqueue(event)`.
- `app/services/opini/review/approve.rb` dan `feedback_decision.rb`: +`ReviewerNotifier.mark_read(article.id)` setelah keputusan sukses.
- `config/locales/opini/review/ui.{id,en,fr,pt}.yml`: kunci `notification.queue_*`.
- Tidak menyentuh `NotificationsController`/`Notifications::CountsController`. Dampak merge upstream: kecil (satu partial upstream, 3 baris).

**Keputusan**
- Action baru `OpiniReviewQueue` (satu baris per peninjau + artikel). Notifikasi penulis (`OpiniReview`) tidak terganggu.
- Penerima dihitung massal (staf + tag moderator kanal artikel dari `users_roles`, dikurangi penulis/co-author/`spam`/`suspended`), bukan memanggil `can_review?` per kandidat, supaya tanpa N+1; aturannya sama dengan `can_review?`. Peran dibaca dari DB.
- Pengajuan ulang memperbarui baris yang ada (`read=false`, `event_id` baru, `notified_at` baru). Event lama yang terlambat dan retry tidak menimpa. Worker hanya memproses pengajuan terbaru yang artikelnya masih `menunggu_tinjauan`.
- Keputusan akhir (setujui, tolak, revisi) dan penarikan ajuan oleh penulis (`withdraw.rb`, +2 baris) menandai notifikasi peninjau `read: true`. Belum ditangani: `return_to_draft` (artikel sudah terbit; biasanya tidak punya baris peninjau).
- Tanpa email ke peninjau; ringkasan harian 08.00 WIB tidak berubah. Tanpa backfill untuk pengajuan lama.
- Flag `opini_review` mati = tidak ada notifikasi.

**Risiko**: lonceng peninjau menambah satu insert per peninjau per pengajuan (via Sidekiq `low_priority`); jumlah staf kecil.
**Deploy**: tanpa migrasi, tanpa ENV baru. Cukup deploy kode.
**Status tes (orkestrator)**: PostgreSQL 17 + pgvector dan Redis dipasang ulang di box (data dev hilang; DB test dimuat dari `db/schema.rb`, tanpa seed). Tiga kegagalan awal pada spec baru disebabkan data seed/urutan job pada spec itu sendiri; spec disesuaikan (abaikan pengguna bawaan DB, bersihkan antrean job sebelum enqueue, hitung per artikel). Spec F7d: 22 contoh, 0 gagal. Regresi gabungan (article, articles requests, api v1 articles, publish worker, services/articles, notifications, opini, i18n, policies): 2.307 contoh, 0 gagal. RuboCop 9 berkas bersih; ERB Lint bersih. Tanpa perubahan JS/aset.

**Deploy staging & uji (8 Des 2026, 23.26 WIB, disetujui user)**: redeploy `opini-portal-staging` (deployment `8c3bu5ptnispzrszpt1qgchu`), commit terdeploy `e9d20efeb`, `/up` 200. Uji lewat runner (`bin/rails runner` via scheduled task sementara `f7tmp-*`):
1. `uji_f7_penulis` mengajukan artikel uji id 11 "Uji F7d notifikasi peninjau" → `menunggu_tinjauan` (belum terbit).
2. Admin `seha` menerima notifikasi `OpiniReviewQueue` (`read=false`, event_id 8); pengaju `uji_f7_penulis` hanya menerima notifikasi penulis `OpiniReview`, tidak ada `OpiniReviewQueue`.
3. Disetujui oleh `seha` (`Opini::Review::Approve`) → artikel terbit, review `disetujui`; notifikasi `OpiniReviewQueue` milik `seha` menjadi `read=true`.
4. Artikel 11 di-unpublish (`Articles::Unpublish`).
5. Notifikasi uji artikel 11 (2 baris: pengaju + seha) dihapus; sisa notifikasi `OpiniReviewQueue` di akun `seha` = 0.
Tulisan @elon yang menunggu tinjauan (id 9, 10) tidak disentuh dan tetap `menunggu_tinjauan`. Semua scheduled task `f7tmp-*` (21) dihapus; tersisa 10 task lama.


## Status malam F8–F12 (9 Des 2026, dikerjakan atas permintaan user; ter-deploy di staging)

**Deploy staging & aktivasi (9 Des 2026, 15.45 WIB, disetujui user):** redeploy `opini-portal-staging` (deployment `xaginseqhegyxiaiezbce1js`), commit terdeploy `b2030c12b` (memuat `a622f7164`), `/up` 200. Migrasi `20261209000000`, `20261209030000`, `20261209030100` berstatus `up`; 4 kolom F12 ada di `articles`. Lewat scheduled task sementara: `opini:{curation,reactions,programs,badges,kinds}:enable` dan `opini:badges:setup` sukses. Runner: kelima flag F8–F12 (dan `opini_review`) `true`; label reaksi locale id = Bermanfaat, Inspiratif, Mencerahkan, Setuju, Tajam; Badge `penulis-terpercaya` ("Penulis Terpercaya") ada, 0 penerima; halaman `/kriteria-kurasi`, `/program-topik`, `/lencana-penulis-terpercaya` ada. HTTP: beranda 200, halaman artikel terbit 200 (menampilkan "Beri nilai" dan label Bermanfaat/Inspiratif), `/mod/kurasi` anonim 302 ke login, `/new` 200, 3 halaman bantuan 200. Beranda belum menampilkan blok Diangkat/Topik/Nilai/Kegiatan karena belum ada data kurasi, topik, nilai, atau event. Tidak ada lencana diberikan dan tidak ada Topik Pilihan diisi (menunggu pilihan user). Artikel @elon id 9 dan 10 masih `menunggu_tinjauan` dan **belum punya jenis** (`opini_kind` kosong), jadi sebelum disetujui jenisnya perlu dilengkapi. Scheduled task sementara (22) dihapus; tersisa 10 task lama.
Semua di `staging`, flag mati secara bawaan, `opini:setup` hanya melaporkan status. Keputusan default yang perlu dikonfirmasi user: [rencana.md](rencana.md#keputusan-default-f8-f12-perlu-konfirmasi-user).

| Fase | Commit | Flag | Rake | Migrasi |
| :--- | :--- | :--- | :--- | :--- |
| F8 Kurasi terlihat | ef3dca66a | `opini_curation` | `opini:curation:{enable,disable,status}` | `20261209000000` (tabel `opini_article_curations`) |
| F9 Reaksi bermakna | 19443508b | `opini_reactions` | `opini:reactions:{enable,disable,status}` | tidak ada |
| F10 Topik Pilihan + Kegiatan | fd335731d | `opini_programs` | `opini:programs:{enable,disable,status,topic[tag,judul,ajakan,minggu],topic_off}` | tidak ada |
| F11 Lencana Penulis Terpercaya | 376e6ba84 | `opini_badges` | `opini:badges:{setup,enable,disable,status,candidates,award[u],revoke[u,alasan]}` | tidak ada |
| F12 Jenis tulisan, sumber, tanggapan | a622f7164 | `opini_article_kinds` | `opini:kinds:{enable,disable,status}` | `20261209030000` (4 kolom `articles` + FK tanpa validasi), `20261209030100` (indeks CONCURRENTLY + validasi FK) |

Langkah deploy (setelah persetujuan user): redeploy staging (migrasi otomatis lewat `AUTO_PREPARE_DB=true`; aset perlu build karena ada SCSS dan JS editor baru), lalu nyalakan per fitur lewat scheduled task Coolify `bin/rails opini:<fitur>:enable`. Untuk F11, jalankan `opini:badges:setup` dulu. Untuk F10, isi topik dengan `opini:programs:topic[...]` atau Admin > Customization > Campaign. Saat F12 dinyalakan, ajuan F7 lama tanpa jenis harus dilengkapi jenisnya sebelum disetujui.

Pekerja: F8–F10 Claude Code (sonnet, effort medium). Claude kena limit 5 jam pukul 02.11 WIB, jadi F11 dilanjutkan Codex (`codex exec -s workspace-write`) dan F12 dikerjakan Codex. RSpec dan migrasi F11–F12 dijalankan orkestrator di luar sandbox. Untuk F12, orkestrator merapikan `db/schema.rb` (hanya kolom, indeks, dan FK baru; urutan indeks lain yang berubah karena versi PG box dikembalikan).

Uji orkestrator F12: spec F12 16 contoh, 0 gagal. Regresi gabungan (article model, articles/stories/API v1 requests, services/articles, publish worker, opini, tasks, i18n, moderations, reactions, notifications, events, user profile, badge_achievement, editor): 2.449 contoh, 0 gagal. Jest `app/javascript/article-form`: 180 lulus dan 29 gagal, dan 29 kegagalan yang sama (ArticleCoverImage, Options, Title; `window.matchMedia`) juga muncul di baseline tanpa F12. `yarn build` lulus. ERB Lint bersih. RuboCop bersih untuk berkas F12; sisa offense hanya di baris upstream. Kegagalan baseline lain yang dicatat: `spec/requests/user/user_suggestions_spec.rb` (2 contoh, gagal juga tanpa F8–F12).

## F8 — Kurasi terlihat (Pilihan, Artikel Utama, Diangkat Kembali)

Dikerjakan 9 Des 2026 (lokal, belum di-commit/deploy). **Flag `opini_curation` mati secara bawaan**; flag mati = beranda, kartu, halaman baca, `/mod` persis seperti sebelumnya (diuji: tanpa badge, hero F2, rute kurasi 404, tanpa panel/tautan). Kriteria tertulis: [kriteria-kurasi.md](kriteria-kurasi.md). Keputusan default: lihat [rencana.md](rencana.md#keputusan-default-f8-f12-perlu-konfirmasi-user).

Perilaku:
- **Pilihan** = `Article#featured` bawaan (semantik tidak diubah). **Artikel Utama**: maks 5 aktif (`Opini::Curation::HEADLINE_SLOTS`), hanya dari Pilihan (menandai Utama memastikan `featured`; mencabut Pilihan mencabut Utama); bila penuh, Utama tertua turun otomatis (tetap Pilihan; dicatat di log `[opini:curation] demoted ...`). **Diangkat Kembali**: terbit ≥ 30 hari, maks 4 tampil di beranda (terbaru diangkat dulu), tidak mengubah `published_at`.
- Siapa: admin, super_admin, super moderator (`Opini::Review.staff?`, peran dari DB). Moderator kanal, trusted, penulis, anonim: 404 (rute) / panel tidak tampil.
- Aksi: `Opini::CurationsController` (`POST/DELETE /mod/kurasi/:article_id/(pilihan|utama|diangkat)`, CSRF bawaan, redirect hanya ke panel artikel atau `/mod/kurasi`, flash Indonesia). Panel "Kurasi" di `moderations/actions_panel` (no-store; viewer dikirim sebagai local). Halaman `/mod/kurasi` (Utama + Diangkat aktif + tombol cabut), tautan dari `/mod` (partial `opini/curation/_mod_link`).
- Beranda: hero memakai Utama aktif terbaru (`headline_at`) sebagai headline, Utama lain lalu Pilihan terbaru sebagai picks (HERO_PICKS = 4, jadi Utama ke-5 hanya cadangan). Tanpa Utama = hero F2. Blok "Diangkat Kembali" di bawah hero (hanya halaman 1, hanya bila ada isi). Badge "Artikel Utama" (prioritas) / "Pilihan" dan "Diangkat Kembali" di kartu, hero pick, dan kicker halaman baca; `Opini::Curation.labels_for` = satu query per daftar (join articles + tabel kurasi).
- Penyimpanan: tabel `opini_article_curations` (`article_id` unik FK cascade, `headline_at/_by_id`, `resurfaced_at/_by_id`, 2 indeks parsial). Utama dianggap aktif hanya bila artikel terbit **dan** masih `featured`, jadi pencabutan Pilihan lewat Admin Forem otomatis menyembunyikan Utama; baris basi dibersihkan saat hero dihitung ulang (`clear_stale_headlines!`). Pilihan diubah dengan `update_columns(featured:)` (menghindari callback/validasi artikel lawas, mis. gerbang tinjauan F7 dan validasi kanal F4); cache edge dibersihkan manual (lihat di bawah). Riwayat = kolom `*_by_id` + log Rails (tanpa tabel audit baru).
- Cache: token versi di `Rails.cache` (`Opini::Curation.cache_token`) hanya masuk kunci fragmen hero, Diangkat Kembali, dan feed lewat helper `opini_curation_cache_key` (kosong saat flag mati, kunci lama tak berubah). Setiap perubahan: `bump_version!`, purge kunci edge `main_app_home_page` + `opini-home`, `article.purge`. Serialisasi perubahan slot dengan advisory lock transaksi.

Flag & rake: `bin/rails opini:curation:enable` (juga membuat halaman DRAFT `/kriteria-kurasi` lewat `Opini::Setup.ensure_curation_page`, tanpa menimpa isi yang sudah diedit admin) / `opini:curation:disable` / `opini:curation:status`. `opini:setup` hanya melaporkan status flag dan merawat halaman kriteria bila flag nyala; tidak pernah menyalakannya.

Berkas baru: `app/models/opini/article_curation.rb`, `app/services/opini/curation.rb`, `app/controllers/opini/curations_controller.rb`, `app/views/opini/curation/{_panel,_mod_link}.html.erb`, `app/views/opini/curations/index.html.erb`, `app/views/opini/articles/_curation_labels.html.erb`, `app/views/opini/home/_resurfaced.html.erb`, `app/assets/stylesheets/opini/_curation.scss`, `config/locales/opini/curation/{id,en,fr,pt}.yml`, `lib/tasks/opini_curation.rake`, `db/migrate/20261209000000_create_opini_article_curations.rb`, `docs/kriteria-kurasi.md`, spec (di bawah). Berkas Opini yang diubah: `app/services/opini/{setup,page_content,home/queries}.rb`, `app/helpers/opini/{card_helper,home_helper}.rb`, `app/views/opini/articles/{_card,_kicker}.html.erb`, `app/views/opini/home/{_hero,_hero_pick,_feed,index}.html.erb`.

Perubahan kode inti (berkomentar "Fork Opini Portal (F8)"; dampak merge kecil):
1. `config/routes.rb`: 3 rute `/mod/kurasi` sebelum `get "/mod/:tag"` (konflik hanya bila blok F7 di sekitarnya berubah).
2. `app/views/moderations/actions_panel.html.erb`: 1 baris render panel; `app/views/moderations/index.html.erb`: 1 baris render tautan.
3. `app/assets/stylesheets/views.scss`: 1 `@import 'opini/curation'`.
Tidak menyentuh `Article`, `db/` tabel inti, atau JS (tanpa `yarn build`).

Migrasi: `20261209000000` (tabel baru saja). Deploy: jalankan migrasi (release task), lalu `bin/rails opini:curation:enable` bila siap; rollback = `opini:curation:disable`.

Risiko/catatan:
- Utama/Diangkat tidak lewat filter skor/akun spam feed (keputusan: kurasi manusia). Staf bertanggung jawab; penulis spam/suspended yang masih terbit tetap bisa tampil bila dikurasi.
- Hanya beranda, hero, dan artikel yang di-purge/diberi token. Kartu "terkait" di halaman baca dan sidebar mengikuti TTL fragmen biasa (30 mnt / 10 mnt). Badge di halaman baca mengikuti purge artikel; saat `opini:curation:disable` halaman artikel basah menunggu TTL edge.
- Mengubah Pilihan lewat Admin Forem tidak mem-purge edge beranda (perilaku upstream; TTL edge 60 detik).
- fr/pt: terjemahan sederhana.
- Tes (lokal): spec baru 46 contoh (`spec/services/opini/curation_spec.rb` 19, `spec/requests/opini/curation_spec.rb` 13, `spec/requests/opini/curation_home_spec.rb` 9, `spec/tasks/opini_curation_spec.rb` 5), 0 gagal; regresi lihat laporan akhir sesi.

## F9 — Reaksi bermakna berbahasa Indonesia + widget "Nilai Tertinggi"

Dikerjakan 9 Des 2026 (lokal, belum di-commit/deploy). **Flag `opini_reactions` mati secara bawaan**; flag mati = label/ikon bawaan Forem persis, widget tidak tampil, kartu seperti sebelumnya (diuji). Keputusan default: [rencana.md](rencana.md#keputusan-default-f8-f12-perlu-konfirmasi-user).

Perilaku (flag nyala):
- Label: like=Bermanfaat, unicorn=Inspiratif, exploding_head=Mencerahkan, raised_hands=Setuju, fire=Tajam (en: Useful/Inspiring/Enlightening/Agree/Sharp). Slug dan data reaksi tidak berubah; readinglist dan privileged tidak dipetakan. Ikon bawaan dipertahankan.
- **Titik override tunggal**: `ReactionCategory#name` (`app/models/reaction_category.rb`) membaca `Opini::Reactions.display_name(slug)` lalu jatuh ke nama bawaan. Dipilih karena satu perubahan kecil menutupi semua pemakai `name`: tombol/tooltip/aria-label drawer (`_multireaction_button`), `_multiple_engagements`, `_reaction_category_resources` (dibaca JS `articleReactions`), `as_json`, `NotificationsHelper#reaction_category_name` (notifikasi agregat), dan serializer feed. Alternatif helper di tiap view lebih banyak menyentuh inti dan mudah terlewat.
- Notifikasi reaksi tunggal memakai `title` terjemahan `views.reactions.category.*`; diubah di `notifications/_single_reaction.html.erb` agar memakai label F9 saat flag nyala.
- Drawer: tombol "Tambah reaksi" menjadi "Beri nilai". Kartu opini: "N nilai" (teks pembaca layar) memakai `public_reactions_count`. Halaman baca: rincian per label sudah ada lewat `_multiple_engagements` (aria-label per kategori).
- Widget "Nilai Tertinggi" (`opini/home/_sidebar_top_rated`, di dalam blok cache sidebar): `Opini::Reactions.top_rated_ids` — satu query agregat pada `reactions` (kategori publik, status valid/confirmed, dibuat ≤ 24 jam, artikel terbit ≤ 7 hari, tidak terjadwal, skor > MINIMUM_SCORE), `HAVING COUNT(*) >= 1`, urut jumlah lalu id, maks 5; hanya ID yang di-cache 10 menit. Konstanta: `TOP_RATED_WINDOW`, `TOP_RATED_ARTICLE_AGE`, `TOP_RATED_LIMIT`, `TOP_RATED_MIN`, `TOP_RATED_TTL`.
- Cache: `Opini::Reactions.cache_token` (kosong saat flag mati) ditambahkan ke kunci `opini_cache_key` (semua fragmen beranda), memuat locale; label tidak dirender di dalam fragmen inti Forem yang ber-cache.

Flag & rake: `bin/rails opini:reactions:enable|disable|status`. `opini:setup` hanya melaporkan (`report_reactions_flag`), tidak pernah membuat/menyalakan flag.

Berkas baru: `app/services/opini/reactions.rb`, `app/views/opini/home/_sidebar_top_rated.html.erb`, `lib/tasks/opini_reactions.rake`, `config/locales/opini/reactions/{id,en,fr,pt}.yml`, `spec/services/opini/reactions_spec.rb`, `spec/requests/opini/reactions_spec.rb`, `spec/tasks/opini_reactions_spec.rb`. Berkas Opini diubah: `app/services/opini/setup.rb`, `app/helpers/opini/home_helper.rb`, `app/views/opini/home/_sidebar.html.erb`, `app/views/opini/articles/_card.html.erb`.

Perubahan kode inti (berkomentar "Fork Opini Portal (F9)"; dampak merge kecil):
1. `app/models/reaction_category.rb`: `attr_reader :name` diganti method `name` (konflik hanya bila upstream mengubah baris `attr_reader`).
2. `app/views/notifications/_single_reaction.html.erb`: 2 baris + `title:`.
3. `app/views/articles/_multiple_reactions.html.erb`: teks tooltip drawer.
Tanpa migrasi, tanpa JS/aset (tanpa `yarn build`).

Deploy: tidak ada migrasi. Setelah deploy jalankan `bin/rails opini:reactions:enable` (membersihkan cache `opini-reactions-v1*` dan purge edge beranda); rollback = `opini:reactions:disable`.

Risiko/catatan:
- Halaman artikel yang sudah di-cache di edge baru berganti label setelah TTL/purge; hanya beranda yang dipurge saat enable/disable.
- Payload feed JSON/native yang memuat nama kategori dapat memakai label lama sampai cache-nya kedaluwarsa.
- Pembaca boleh memberi beberapa nilai (perilaku Forem), jadi jumlah nilai bisa melebihi jumlah pembaca.
- fr/pt: terjemahan sederhana.
- `Stories::FeedSerializer` (fragmen JSON feed, TTL 6 jam, kunci tanpa token flag) dapat membawa label lama hingga 6 jam setelah flag diubah; tidak disentuh agar inti minimal. Respons JSON/API yang memuat `ReactionCategory#as_json` ikut berlabel Indonesia saat flag nyala.
- Widget tidak menyaring penulis spam/suspended atau reaksi diri sendiri (hanya skor artikel > MINIMUM_SCORE dan status reaksi valid/confirmed). Kunci i18n `opini.reactions.top_rated.aria_label` belum dipakai view.
- Hasil review subagen: tanpa Critical; Important (cache fragmen feed, purge artikel, `delete_matched`) ditangani: `delete_matched` dihapus, sisanya didokumentasikan.
- Tes: spec baru 22 contoh (service 14, request 7, rake 3 — angka akhir di laporan sesi), 0 gagal; regresi spec/requests/opini + spec/services/opini + reactions/reaction/notifications_helper/i18n/tasks opini: 677 contoh, 0 gagal (sebelum perbaikan review; spec F9 + i18n diulang: 26 contoh, 0 gagal).

## F10 — Topik Pilihan (campaign) dan kegiatan ringan

Dikerjakan 9 Des 2026 (lokal, belum di-commit/deploy). **Flag `opini_programs` mati secara bawaan**; flag mati = beranda/editor persis seperti sebelumnya (diuji). Keputusan default: [rencana.md](rencana.md#keputusan-default-f8-f12-perlu-konfirmasi-user).

Perilaku (flag nyala):
- **Topik** = `Settings::Campaign` bawaan (tanpa model/migrasi): `display_name` judul, `featured_tags[0]` tag utama, `call_to_action` ajakan, `url` tautan opsional (hanya http(s) atau jalur relatif tanpa `//` dan `\`), `sidebar_enabled` aktif, `articles_expiry_time` masa tayang (minggu). Aktif hanya bila flag + `sidebar_enabled` + tag ada (`Opini::Programs.topic`).
- Beranda (hal. 1): banner "Topik Pilihan" (`opini/home/_topic`) setelah blok Diangkat Kembali: judul, ajakan, tombol "Tulis tentang topik ini" → `/new/<tag>` (route bawaan Forem, prefill tag; editor F4 tidak perlu diubah), "Lihat semua tulisan" → `/t/<tag>`, serta ≤5 tulisan terbit (`full_posts`) terbaru bertag utama dalam masa tayang. Fragment cache memakai `opini_cache_key`, yang kini memuat `Opini::Programs.cache_token` (kosong bila flag mati; berisi hash Settings::Campaign saat nyala, jadi berubah segera saat Campaign diedit).
- Widget sidebar "Kegiatan" (`_sidebar_events`, di blok cache sidebar): ≤3 `Event` `published` dengan `end_time` ≥ sekarang, urut `start_time`; tautan lewat `event_link_target`; tersembunyi bila kosong. Format waktu `time.formats.opini_event` numerik + zona (id.yml bawaan tidak punya nama bulan). Halaman event bawaan diuji tidak ada "translation missing" pada locale id.
- Editor: `opini/articles/_programs_hint` dirender di `articles/new.html.erb` (teks server-render "Topik Pilihan pekan ini: <judul> — tambahkan tag #<tag>"; tag tidak dipaksa; tanpa JS).
- Halaman bantuan `program-topik` (DRAFT, pola Setup/PageContent) dibuat saat `opini:programs:enable`; tidak menimpa editan admin.

Flag & rake: `opini:programs:enable|disable|status`; `opini:programs:topic[tag,judul,ajakan,minggu]` (idempoten; tag baru dibuat `supported: true`; bila tag berganti judul/ajakan lama dikosongkan; tag tidak valid → abort rapi) dan `opini:programs:topic_off` (`sidebar_enabled=false`). Rake topic bekerja juga saat flag mati. `opini:setup` hanya melaporkan (`report_programs_flag`).

Berkas baru: `app/services/opini/programs.rb`, `app/views/opini/home/{_topic,_sidebar_events}.html.erb`, `app/views/opini/articles/_programs_hint.html.erb`, `app/assets/stylesheets/opini/_programs.scss`, `lib/tasks/opini_programs.rake`, `config/locales/opini/programs/{id,en,fr,pt}.yml`, `spec/services/opini/programs_spec.rb`, `spec/requests/opini/programs_spec.rb`, `spec/tasks/opini_programs_spec.rb`. Berkas Opini diubah: `setup.rb`, `page_content.rb`, `helpers/opini/home_helper.rb`, `views/opini/home/{index,_sidebar}.html.erb`, `stylesheets/views.scss` (1 import).

Perubahan kode inti ("Fork Opini Portal (F10)"): hanya `app/views/articles/new.html.erb` (1 baris render partial; kosong bila flag mati; dampak merge sangat kecil). Tanpa migrasi, tanpa JS (tanpa `yarn build`).

Deploy: tidak ada migrasi. Opsional: `bin/rails "opini:programs:topic[lingkungan,Judul,Ajakan,4]"`, lalu `bin/rails opini:programs:enable` (purge edge beranda); rollback = `opini:programs:disable`. Halaman `program-topik` DRAFT menunggu review pemilik.

Risiko/catatan:
- Mengatur topik juga menyalakan `Settings::Campaign.sidebar_enabled`; sidebar kampanye bawaan Forem baru tampil bila `sidebar_image` terisi (`Campaign#show_in_sidebar?`), terlepas dari flag. Admin yang mengisi gambar akan melihat sidebar bawaan di halaman yang memakainya.
- Daftar tulisan topik di-cache 10 menit di dalam fragment 10 menit (data bisa basi ≤ ~20 menit; artikel yang di-unpublish tetap tampil sampai itu).
- `call_to_action` kosong tidak ditampilkan (default Forem "Bagikan proyek Anda" bisa muncul bila Campaign belum pernah diisi). Waktu event tampil dalam `Time.zone` situs dengan label zona.
- Tidak ada hadiah/pendaftaran berbayar/operasional luring (menunggu keputusan user).
- Flake lama, bukan F10: `spec/services/opini/setup_spec.rb` membocorkan cache Settings (default_locale=id) sehingga `spec/requests/events_spec.rb:20` bisa gagal bila dijalankan setelahnya dalam satu proses (terbukti: `setup_spec` + `events_spec --order defined`). `events_spec` sendirian lulus.
- Review subagen terpisah: tanpa Critical; Important (`full_posts`, reset judul/ajakan saat tag berganti) dan Minor (tag tidak valid → ArgumentError, `\` pada URL, format tanggal) diperbaiki dan diuji; sisanya didokumentasikan di atas.
- Tes: spec baru 34 contoh (service 18, request 10, rake 6), 0 gagal; regresi `spec/requests/opini spec/services/opini spec/tasks/opini_{curation,reactions,review,programs}_spec.rb spec/requests/{stories_index,admin/configs}_spec.rb spec/i18n_spec.rb`: 709 contoh, 0 gagal; `spec/requests/events_spec.rb`: 30 contoh, 0 gagal (sendirian). Rubocop & erb_lint berkas F10 bersih.

## F11 — Lencana Penulis Terpercaya

Perubahan ada di working tree `staging` (9 Des 2026), dengan verifikasi database dan commit oleh orkestrator. Flag `opini_badges` mati secara bawaan. Belum di-deploy. Tidak ada migrasi, perubahan skema, ENV baru, atau JavaScript baru.

- **Alur redaksi.** Forem menyimpan lencana `penulis-terpercaya` sebagai Badge dan pemberiannya sebagai BadgeAchievement. Admin dapat mengelola lencana lewat Admin > Badges. Rake pemberian memakai pesan Indonesia dan mempertahankan perilaku notifikasi Forem, termasuk email bagi penerima yang mengaktifkannya. Lencana yang terlihat di profil F4, byline dan kotak penulis F3, serta kartu Opini menautkan halaman kriteria. Peran F7 `opini_trusted_writer` dikelola terpisah.
- **Kriteria.** Akun minimal 60 hari, minimal 5 artikel terbit, minimal 2 Pilihan atau Artikel Utama, dan profil berisi nama, foto, ringkasan, serta tautan situs atau sosial. Utama merupakan bagian dari `featured` di F8 sehingga satu artikel dihitung satu kali. Pemeriksaan sanksi menggunakan peran `suspended`, `spam`, dan `comment_suspended`. Penghapusan permanen artikel tidak menyimpan riwayat moderator dan penulis yang bisa dicocokkan secara murah. Foto terisi termasuk avatar yang dibuat saat pendaftaran karena Forem menyimpannya di kolom yang sama. Admin menilai foto dan kualitas secara manual. Tanpa unggah identitas. Verifikasi figur publik dan lembaga ditunda.
- **Pencabutan dan cache.** Rake menghapus achievement dan mencatat alasan pada log Rails. Admin tetap dapat menggunakan penghapusan bawaan tanpa kolom alasan. Pemberian tunggal dari Admin dan rake memakai kunci transaksi pada pengguna. Set ID pemegang diambil sekali per permintaan, dengan TTL 10 menit. Pemberian, pencabutan, dan perubahan slug terkait mengganti versi kunci fragmen dan menjadwalkan purge Fastly untuk beranda, profil, serta halaman baca, termasuk kartu artikel terkait. Jika hanya mengubah flag lewat Admin, HTML edge yang sudah tersimpan mengikuti TTL yang berlaku. Task `enable` dan `disable` juga menjadwalkan purge. Fallback berbasis path membersihkan beranda.

### Berkas dan dampak merge

- Baru: `app/services/opini/writer_badge.rb`, `app/helpers/opini/writer_badge_helper.rb`, `app/views/opini/badges/_writer_badge.html.erb`, aset `app/assets/images/opini/penulis-terpercaya.png` dan `app/assets/stylesheets/opini/_badges.scss`, locale id/en/fr/pt di `config/locales/opini/badges/`, task `lib/tasks/opini_badges.rake`, serta `spec/requests/opini/writer_badge_spec.rb`, `spec/services/opini/writer_badge_spec.rb`, dan `spec/tasks/opini_badges_spec.rb`.
- Fork: `Opini::Setup` dan `Opini::PageContent` menyiapkan halaman publik dengan penanda DRAFT tanpa menimpa halaman admin yang sudah melepas penanda pengelolaan. `Opini::HomeHelper` memasukkan versi lencana ke kunci fragmen. Concern beranda dan profil menambahkan kunci edge. Template profil, kotak penulis, kartu, dan pilihan hero memakai partial lencana yang sama.
- Inti Forem: `app/models/badge.rb` membatalkan cache saat slug terkait berubah. `app/models/badge_achievement.rb` menserialkan pemberian tunggal F11 dan membatalkan cache setelah transaksi. Periksa konflik lokal bila upstream mengubah callback model atau alur penguncian. `app/controllers/stories_controller.rb` menambahkan kunci edge pada halaman baca F3 agar kartu terkait bisa ikut dihapus dari cache. `app/views/articles/show.html.erb` menempatkan lencana di byline F3. Bagian yang perlu diperiksa saat merge adalah header cache artikel dan markup byline. `app/assets/stylesheets/views.scss` mengimpor SCSS baru dan memerlukan build aset saat deploy.

### Operasi setelah rilis oleh orkestrator

1. Jalankan `bin/rails opini:badges:setup` untuk membuat lencana dan Page DRAFT di `/lencana-penulis-terpercaya`. Tinjau teks kriteria di Admin > Pages. `opini:setup` melaporkan flag, dengan pembuatan halaman hanya jika flag sudah aktif.
2. Jalankan `bin/rails opini:badges:status` dan `bin/rails opini:badges:candidates`. Setelah siap, jalankan `bin/rails opini:badges:enable` atau nyalakan lewat Admin > Feature Flags. Gunakan `bin/rails opini:badges:disable` untuk mematikan tampilan Opini. Lencana Forem yang sudah diberikan masih tersedia di fitur bawaan.
3. Gunakan `bin/rails 'opini:badges:award[username]'` dan `bin/rails 'opini:badges:revoke[username,alasan]'` untuk perubahan manual dengan jejak log. Catat keputusan kebijakan di HANDOFF tanpa menyalin alasan pribadi tiap akun.

### Verifikasi

- `bundle exec rspec spec/i18n_spec.rb` lulus, 4 contoh dan 0 gagal. Jest terarah dengan `yarn jest --runInBand --runTestsByPath app/javascript/packs/__tests__/opiniHome.test.js app/javascript/packs/__tests__/opiniArticle.test.js` lulus, 12 tes dan 0 gagal pada 2 suite. `yarn build`, kompilasi Sass terarah, ERB Lint 6 berkas, dan `git diff --check` lulus.
- RuboCop pada 14 berkas menemukan 38 pelanggaran lama di `badge_achievement.rb` dan `stories_controller.rb`. Baris F11 serta berkas lainnya bersih. Percobaan Jest awal memakai skrip paket yang menyertakan direktori tes bawaan dan dihentikan setelah menemukan kegagalan `window.matchMedia` di suite `ArticleCoverImage`. Perintah Jest terarah di atas memeriksa suite F2–F3.
- RSpec berbasis Rails berhenti di `ActiveRecord::Migration.maintain_test_schema!` karena sandbox menolak akses soket PostgreSQL lokal. Percobaan terarah F11 menjalankan 0 contoh, 0 kegagalan contoh, dan 3 galat pemuatan. Regresi gabungan menjalankan 0 contoh, 0 kegagalan contoh, dan 55 galat pemuatan. Jalankan perintah berikut di luar sandbox sebelum menandai F11 terverifikasi.

  ```bash
  bundle exec rspec spec/requests/opini spec/services/opini spec/models/badge_spec.rb spec/models/badge_achievement_spec.rb spec/requests/user/user_profile_spec.rb spec/requests/user/user_profile_comments_spec.rb spec/requests/stories_index_spec.rb spec/requests/stories_show_spec.rb spec/requests/admin/badge_achievements_spec.rb spec/workers/badge_achievements/badge_award_worker_spec.rb spec/tasks/opini*_spec.rb --fail-fast
  ```

  Pemeriksaan sintaks dan gaya yang dijalankan pada berkas F11.

  ```bash
  bundle exec rubocop --cache false app/helpers/opini/home_helper.rb app/helpers/opini/writer_badge_helper.rb app/models/badge_achievement.rb app/services/opini/page_content.rb app/services/opini/setup.rb app/services/opini/writer_badge.rb lib/tasks/opini_badges.rake spec/requests/opini/writer_badge_spec.rb spec/services/opini/writer_badge_spec.rb spec/tasks/opini_badges_spec.rb app/controllers/concerns/opini/home_rendering.rb app/controllers/concerns/opini/profile_rendering.rb app/controllers/stories_controller.rb app/models/badge.rb
  bundle exec erb_lint app/views/articles/show.html.erb app/views/opini/articles/_author_box.html.erb app/views/opini/articles/_card.html.erb app/views/opini/badges/_writer_badge.html.erb app/views/opini/home/_hero_pick.html.erb app/views/opini/profile/_header.html.erb
  ```

- **Verifikasi orkestrator (9 Des 2026, 02.30 WIB, di luar sandbox):** pekerja Claude Code kena limit di tengah fase, dilanjutkan Codex; RSpec tidak bisa jalan di sandbox Codex. Orkestrator memperbaiki 4 kegagalan (kartu dan hero pick memanggil `user.id` pada `Articles::CachedEntity`, kini `story.user_id`; spec memakai `has_role?` privat). Spec F11: 26 contoh, 0 gagal. Regresi gabungan (opini, tasks, i18n, stories, articles, badge, badge_achievement, user, admin badges, reactions, events): 1.861 contoh, 2 gagal di `spec/requests/user/user_suggestions_spec.rb`, yang juga gagal di baseline tanpa F11 (bukan regresi F11).

## Langkah berikutnya
1. F4 sudah di-deploy ke staging (6 Des 2026 malam WIB). Branding DikabarinAja utuh; flag `opini_editor` dan `opini_profile` sudah menyala; migrasi `main_image_caption` dan `curator_note` sudah diterapkan saat boot. Beranda `<title>` kini "DikabarinAja". Profil `/seha` merender markup opini.
2. Jalankan kembali suite RSpec F5 dan tinjau tampilan desktop serta mobile di lingkungan lokal dengan PostgreSQL, Redis, dan server dev aktif.
3. Review/merge `staging` → `main` lewat PR bila diperlukan.
4. Keputusan pemilik portal mencakup nama final/domain, isi lima halaman DRAFT dan surel pengaduan, kebijakan sanksi, serta kebutuhan antrean komentar atau notifikasi penindakan. Pilihan URL publik R2 untuk produksi masih terbuka.

Deploy staging F4 (6 Des 2026, disetujui user): aplikasi `opini-portal-staging` (deployment `fop349czdsitrfkqegsy1jmm`, commit `b8456080a`) finished, web/postgres/redis/sidekiq healthy, durasi sekitar 6 menit 59 detik (21:21–21:28 WIB). Task `opini-setup` sukses: branding admin (DikabarinAja + logo) tidak ditimpa; flag `opini_home` dan `opini_article` sudah ada tidak diubah; flag `opini_editor` dan `opini_profile` dinyalakan. Migrasi saat boot: `AddMainImageCaptionToArticles` (0.02s) dan `AddCuratorNoteToArticles` (0.002s) sukses (log web; ada peringatan strong_migrations "No lock timeout set", kolom nullable tanpa default, cepat). Verifikasi `curl -H "Host: opini-staging.168.110.210.173.sslip.io" http://168.110.210.173/`: beranda HTTP 200, `<title>DikabarinAja</title>`, markup opini-home; `/enter` 200; `/seha` 200 dengan markup `opini-profile` (tab Terbit/Pilihan/Tentang), judul "Seha - DikabarinAja".

### F4 — Catatan QA (6 Des 2026)
- Tes: RSpec 1.654 contoh, 0 gagal (opini, i18n, stories, articles, user, admin/articles, services/articles). Jest: 3 suite upstream (`ArticleCoverImage`, `Options`, `Title`; 29 tes) gagal sama persis di baseline HEAD `08db32b38` (dicek dengan worktree), tes baru lulus. RuboCop berkas baru: bersih. Offense di `articles_controller.rb`/`stories_controller.rb`/`layouts/application.html.erb` sudah ada di upstream.
- Editor Opini hanya muncul pada editor "rich" (`version == "v2"`, default pengguna baru; enum `Users::Setting.editor_version` v2=0, v1=1). Pengguna yang memilih editor basic markdown (front matter, v1) dan artikel berfront-matter dibuka di editor basic tanpa panel Opini.
- Screenshot dev: `/workspace/opini-shots/f4-*.png`. Skrip bantu (dev saja): `/workspace/opini-notes/devlogin.sh`, `cdpshot.py`.


## Status deploy staging F5/F5b (7 Des 2026)
- F5 (`5c96d3a7c`) dan F5b (`9acf6b8fd`) ter-deploy ke staging pada 7 Des 2026 07:13–07:28 WIB (sekitar 15 menit). Tanpa migrasi baru. Task `opini-setup` dijalankan: tautan `/report-abuse` ditambahkan dan flag `opini_channel_mod` dinyalakan. Verifikasi HTTP (IP + Host): `/` 200 berjudul DikabarinAja, `/report-abuse` 200 berbahasa Indonesia, footer memuat "Laporkan Pelanggaran".

### F6 — SMTP Brevo (7 Des 2026, disetujui user)
- Penyedia Brevo: `SMTP_ADDRESS=smtp-relay.brevo.com`, port 587, `SMTP_AUTHENTICATION=login`,
  `SMTP_USER_NAME=c16b64001@smtp-brevo.com`, `SMTP_DOMAIN=elzyna.com`, `DEFAULT_EMAIL=noreply@elzyna.com`.
  Password hanya di env Coolify (`SMTP_PASSWORD`, `is_shown_once`, `is_literal`, runtime-only) dari `BREVO_SMTP_KEY` di box; tidak ada di repo/log.
- Compose: variabel SMTP ditambah ke blok `x-app-env` (web dan sidekiq, default kosong).
- `opini:setup` mengisi `Settings::SMTP` dari ENV hanya jika baris di DB kosong (nilai admin tidak ditimpa; baris kosong tidak menahan ENV).
  `Settings::General.contact_email` diisi dari `DEFAULT_EMAIL` hanya jika belum ada di DB (berhasil diisi `noreply@elzyna.com`).
- Verifikasi: `ForemInstance.smtp_enabled?` = true. Email uji reset password (bukan akun admin) terkirim `deliver_now` ke Gmail user
  (`sehanoor49@gmail.com`): From `DikabarinAja <noreply@elzyna.com>`, subject "Reset password instructions", masuk Inbox
  7 Des 2026 18:19 WIB. Autentikasi `login` sukses (tidak perlu ganti ke `plain`). `GET /confirm-email` 200
  ("Confirm your email - DikabarinAja"); pendaftar baru diarahkan ke sini karena SMTP aktif.
- Temuan dan perbaikan: ActiveJob di production tadinya memakai adapter `:async` (railtie ActiveJob di `config/application.rb`
  dinonaktifkan upstream), sehingga `deliver_later` dari proses singkat bisa hilang. Setelah hook
  `config.active_job.queue_adapter = :sidekiq` (`production.rb` + `config/initializers/opini_active_job.rb`) di-deploy,
  adapter terverifikasi `SidekiqAdapter`. Email uji kedua diantrekan `ActionMailer::MailDeliveryJob` ke `Sidekiq(default)`
  dan sampai Inbox 7 Des 2026 18:33 WIB. Antrean default/retry kosong; satu job mati di Sidekiq adalah
  `Discover::RegisterWorker` (pendaftaran instans ke discover.forem.com, tidak terkait SMTP).
- Nama tampilan pengirim mengikuti `Settings::Community.community_name` ("DikabarinAja", tanpa spasi), bukan "Dikabarin Aja".
  Mengubah ini akan mengubah nama komunitas di seluruh situs; tidak diubah di F6.
- Akun uji `uji_f6` email dikembalikan ke alamat semula setelah uji kirim.

Catatan F7b (orkestrator): penyaringan notifikasi F7 di `NotificationsController`/`Notifications::CountsController` sengaja dibatalkan agar jalur notifikasi upstream (query panas) tidak berubah saat flag mati. Notifikasi tinjauan lama tetap tampil sebagai riwayat bila fitur dimatikan.

## Status deploy staging F7 (8 Des 2026)

User menyetujui "Deploy F7 ke staging dan nyalakan". Redeploy app Coolify `opini-portal-staging` (deployment `0ozpfdughhumeaxqetxx7tds`, commit `80938cc195`) selesai dan sehat; `/up` 200, beranda `<title>DikabarinAja</title>` (branding admin utuh). Migrasi F7a (`create_article_reviews`, `create_article_review_events`) diterapkan saat boot: kedua tabel ada, versi skema `20261207130100`.

Langkah yang dijalankan lewat scheduled task Coolify (semua task disabled, container `web`):
1. `bin/rails opini:setup` — flag `opini_review: mati (belum dibuat)`; setup tidak menyalakannya.
2. `bin/rails "opini:review:grandfather[1]"` — 1 penulis diberi status lulus: `seha` (5 artikel terbit). `uji_f6` tidak punya artikel terbit sehingga tidak ikut.
3. `bin/rails opini:review:enable` — flag `opini_review` nyala. ENV `OPINI_REVIEW_ENABLED=true`.
4. Sidekiq Cron memuat `opini_review_digest` (`0 8 * * * Asia/Jakarta`, `Opini::ReviewDigestWorker`); tidak perlu scheduled task Coolify terpisah.

Uji alur di staging (lewat service, bukan browser; akun penulis baru `uji_f7_penulis`, email plus-alias `sehanoor49+ujif7@...`, kredensial di `/workspace/opini-portal-secrets/uji-f7-penulis.txt`):
- Draf → tekan Terbit → `published=false`, review `menunggu_tinjauan`; artikel tidak terlihat publik (404) dan tidak ada di beranda.
- Admin `seha` memberi Perlu Revisi (alasan `sumber_kurang` + catatan) → `perlu_revisi`; notifikasi in-app `OpiniReview` dan email "Needs revision" terkirim ke penulis.
- Penulis memperbaiki isi dan mengajukan ulang → `menunggu_tinjauan`, putaran 2.
- Admin Terbitkan → `published=true`, review `disetujui`; halaman publik 200. Riwayat event: diajukan, perlu_revisi, diajukan_ulang, disetujui. Email "Approved" terkirim.
- Penulis lama `seha` (admin + lulus) menerbitkan langsung: `published=true`, tanpa baris review.
- Pembersihan: kedua artikel uji (id 7 penulis baru, id 8 penulis lama) di-unpublish; URL publik kembali 404.

Catatan:
- Scheduled task Coolify membatasi panjang `command` sekitar 255 karakter dan menolak beberapa pola kutip/`;` (HTTP 500). Skrip runner diunggah per potongan base64 (≤170 karakter) lewat beberapa task lalu digabung dan dijalankan.
- Antarmuka browser (banner editor, layar `/mod/tinjauan` dengan login) belum diuji manual; `/mod/tinjauan` anonim mengalihkan ke login (302).
- Untuk mematikan fitur: `bin/rails opini:review:disable` (data review tetap ada) atau set ENV `OPINI_REVIEW_ENABLED=false` lalu redeploy. Menyalakan lagi: `bin/rails opini:review:enable`.

## Insiden konfirmasi email akun lama (8 Des 2026, 11.11 WIB)
- Gejala: akun lama `seha` (email `rumahketan89@...`, super admin, dibuat 6 Des sebelum SMTP aktif) tidak bisa login; muncul halaman "Great! Now confirm your email address."; kirim ulang email konfirmasi tidak diterima.
- Penyebab: user dibuat saat SMTP belum aktif, sehingga `confirmed_at` kosong (Devise tidak mengirim konfirmasi bila `confirmation_required?` = false). Setelah SMTP Brevo aktif (F6, 7 Des 18.19 WIB), `User#confirmation_required?` = `!confirmed? && smtp_enabled?` menjadi true, jadi akun lama tanpa `confirmed_at` diblokir (`active_for_authentication?` false). `unconfirmed_email` kosong, jadi bukan kasus ganti email/reconfirmable.
- Email kirim ulang: `confirmation_sent_at` dan `confirmation_token` akun `seha` kosong, artinya tidak pernah ada instruksi konfirmasi yang dibuat untuk akun ini. Satu-satunya job `DeviseMailer#confirmation_instructions` di log Sidekiq (10.40 WIB) untuk user 7 (`elon`, akun baru) dan sukses; antrean kosong, retry 0, dead hanya `Discover::RegisterWorker` lama. Sidekiq memproses semua antrean termasuk `mailers`. Tidak ada bug konfigurasi email; tidak ada perubahan kode.
- Perbaikan data (rails runner via scheduled task Coolify, `update_column(:confirmed_at, Time.current)`): `seha` dan `huang` (dibuat 7 Des 14.49, sebelum SMTP) dikonfirmasi. Akun uji `uji_f6` dan `cyszqbmuojeg` ("Tes Opini Dev", example.com) dibiarkan belum terkonfirmasi.
- Verifikasi: `seha` `active_for_authentication?` = true. Tidak perlu redeploy (perubahan data saja).
- Catatan produksi: sebelum SMTP diaktifkan di produksi, konfirmasi dulu semua user lama yang `confirmed_at`-nya kosong agar tidak terkunci seperti ini.

## F12 — Jenis tulisan, sumber, dan tanggapan

Implementasi lokal di `staging`. Commit, migrasi, dan deploy menunggu orkestrator. Flag `opini_article_kinds` mati secara bawaan. `bin/rails opini:kinds:status` melaporkan status, `bin/rails opini:kinds:enable` dan `bin/rails opini:kinds:disable` mengubah flag dan membersihkan cache edge. `opini:setup` hanya membaca status. Flag dapat diubah juga lewat Admin > Feature Flags. Perubahan melalui Admin mengikuti TTL cache edge.

### Alur dan keputusan

- Jenis Opini, Fakta, Pengalaman, dan Fiksi wajib saat artikel lengkap diterbitkan atau diajukan ke F7. Draf biasa dapat disimpan tanpa jenis. Artikel terbit lama tanpa jenis tetap dapat diedit dan tampil tanpa label. Artikel yang dijadwalkan sebelum flag aktif dapat tayang tanpa label karena Forem menayangkan jadwal tanpa penyimpanan ulang. Ajuan F7 yang masih tertunda perlu dilengkapi penulis sebelum disetujui. Digest F7 mencakup metadata F12 pada ajuan yang sudah memiliki jenis.
- Fakta memerlukan sumber atau penanda Belum terverifikasi dengan sumber kosong. Jenis lain boleh mengisi sumber. Batas 20 baris dan 500 karakter per baris. Tautan HTTP(S) memakai `rel="nofollow ugc noopener"` dan rujukan lain ditampilkan sebagai teks. Sumber gambar di badan artikel belum wajib. Caption sampul F4 tetap berlaku.
- Prefill memakai `/new?source_id=<id>`, parameter yang sudah diizinkan Fastly. Artikel asal harus berupa artikel lengkap yang sedang tayang, tanpa status arsip/spam dan dengan penulis non-spam. Tombol tampil untuk pengguna login. Tanggapan boleh memiliki tanggapan sendiri. Halaman baca menampilkan satu asal dan maksimal lima balasan langsung terbaru beserta total. Notifikasi penulis asal menjadi usulan berikutnya.
- Flag F12 memakai editor v2 walaupun F4 mati. Validasi server juga berlaku untuk API v0/v1. Integrasi noninteraktif yang menerbitkan artikel lengkap, termasuk impor otomatis, perlu cara mengisi metadata sebelum fitur diaktifkan. Tipe Forem `status` dan `fullscreen_embed` berada di luar F12.
- Kartu beranda menambah satu kolom pada query yang sudah ada dan menyertakan flag pada kunci fragmen. Halaman baca memuat asal dan balasan secara terbatas tanpa kueri per balasan. Saat aktif, cache edge artikel lengkap berumur 60 detik dan memiliki kunci artikel terkait serta identitas penulis asal. Artikel yang sudah di-cache sebelum rilis mungkin belum memiliki kunci `opini-article-kinds`. Pada aktivasi pertama, bersihkan cache laman baca lama lewat mekanisme edge yang berlaku atau tunggu kedaluwarsa. Balasan baru dapat perlu menunggu sampai 60 detik pada halaman asal.

### Berkas dan dampak merge

- Baru di namespace Opini: `app/services/opini/article_kinds.rb`, `app/models/concerns/opini/article_meta.rb`, `app/helpers/opini/article_kinds_helper.rb`, `app/views/opini/articles/_kind_details.html.erb`, `app/assets/stylesheets/opini/_kinds.scss`, `app/javascript/article-form/opini/ArticleKinds.jsx`, `config/locales/opini/kinds.{id,en,fr,pt}.yml` dan `lib/tasks/opini_kinds.rake`.
- Namespace Opini yang diperbarui: `app/services/opini/{editor,review,setup}.rb`, `app/helpers/opini/home_helper.rb`, `app/views/opini/articles/_{card,footer,kicker}.html.erb`, `app/views/opini/home/_hero_pick.html.erb` dan `app/javascript/article-form/opini/validation.js`.
- Titik inti Forem: `app/models/article.rb` menyertakan concern. `app/controllers/articles_controller.rb` dan `app/services/articles/builder.rb` menyamakan versi prefill dengan editor v2 dan controller mengizinkan atribut F12. `app/controllers/concerns/api/articles_controller.rb` dan `app/services/articles/attributes.rb` meneruskan atribut melalui jalur API dan simpan bawaan. Konflik merge mungkin muncul pada daftar parameter dan jalur pembuatan editor.
- Titik inti tampilan: `app/controllers/stories_controller.rb` memasang kunci dan TTL edge untuk data lintasartikel. `app/views/articles/{show,_v2_form}.html.erb` memasang tampilan baca dan konfigurasi editor. `app/javascript/article-form/articleForm.jsx` dan `app/javascript/article-form/components/Form.jsx` memasang bidang, penyimpanan lokal, dan judul galat. `app/assets/stylesheets/views.scss` mengimpor CSS. Perubahan upstream pada header/footer artikel atau siklus state editor perlu diperiksa saat merge. Build ulang aset.
- Spec baru: `spec/models/opini/article_meta_spec.rb`, `spec/requests/opini/article_kinds_spec.rb`, `spec/tasks/opini_kinds_spec.rb`, dan `app/javascript/article-form/opini/__tests__/ArticleKinds.test.jsx`. Kontrak API diperbarui di `spec/requests/api/v1/docs/articles_spec.rb`, `spec/swagger_helper.rb`, dan `swagger/v1/api_v1.json`.

### Migrasi dan operasi oleh orkestrator

Penyimpanan opsi A mengikuti kolom artikel F4. Kolom `articles.opini_kind`, `opini_sources`, `opini_unverified`, dan `opini_responds_to_id` menghindari join tambahan saat memuat editor dan kartu. Migrasi `20261209030000_add_opini_article_kinds_to_articles` menambah kolom dan FK yang mengosongkan referensi saat artikel asal dihapus. Migrasi `20261209030100_index_opini_article_replies` membuat indeks parsial konkuren dan memvalidasi FK melalui koneksi langsung. Tanpa backfill. `db/schema.rb` menunggu hasil migrasi orkestrator.

Jalankan perintah berikut secara terpisah.

```bash
RAILS_ENV=test bin/rails db:migrate
bin/rails db:migrate
bundle exec rspec spec/models/article_spec.rb spec/models/opini spec/requests/articles_spec.rb spec/requests/articles_manage_pins_spec.rb spec/requests/articles spec/requests/stories_index_spec.rb spec/requests/stories_show_spec.rb spec/requests/stories_performance_fix_spec.rb spec/requests/stories spec/requests/api/v1/articles_spec.rb spec/requests/api/v1/docs/articles_spec.rb spec/services/articles spec/workers/articles/publish_worker_spec.rb
bundle exec rspec spec/requests/opini spec/services/opini spec/i18n_spec.rb spec/tasks/opini*_spec.rb
bundle exec rake rswag:specs:swaggerize
```

Setelah verifikasi, commit perubahan dan hasil `db/schema.rb` di `staging`. Saat rilis, jalankan migrasi sebelum mengaktifkan flag dan bangun ulang aset. Flag dapat tetap mati sampai pemilik portal menyetujui aktivasi.

### Verifikasi

- RSpec baru tertahan pada pemuatan `rails_helper` karena socket PostgreSQL ditolak sandbox. Hasil percobaan awal 0 contoh, 0 gagal, 3 galat pemuatan. Regresi database dan migrasi perlu dijalankan orkestrator. Generator RSwag terhambat oleh penyebab yang sama. Spec dan JSON OpenAPI diselaraskan langsung, menunggu konfirmasi dari hasil generator.
- `bundle exec rspec spec/i18n_spec.rb` lulus dengan 4 contoh dan 0 gagal.
- `yarn jest --runInBand --runTestsByPath app/javascript/article-form/opini/__tests__/ArticleKinds.test.jsx app/javascript/article-form/opini/__tests__/validation.test.js app/javascript/article-form/components/__tests__/Form.test.jsx app/javascript/article-form/__tests__/actions.test.js` lulus dengan 41 tes dan 0 gagal.
- `yarn jest --runInBand app/javascript/article-form` menghasilkan 180 lulus dan 29 gagal. Baseline `376e6ba84` mempunyai 177 lulus dan 29 gagal pada tiga suite yang sama, yaitu `ArticleCoverImage`, `Options`, dan `Title`.
- `yarn build` lulus. SCSS F12 dikompilasi dengan SassC. `bundle exec erb_lint` lulus pada tujuh template yang diubah.
- `bundle exec rubocop --cache false` dijalankan pada 21 berkas Ruby/Rake yang baru atau diubah. Ada 89 offense bawaan di lima berkas inti dan 0 offense baru, dibandingkan dengan baseline `376e6ba84`.
- Reviewer terpisah memeriksa parser, prefill, validasi masukan, serta visibilitas dan cache. Masukan kritis dan penting ditangani. Verifikasi visual dengan server Rails masih menunggu database.

## UX1 - Kredibilitas konten publik (UX-01a, UX-01b, UX-02)

Keputusan user: banner DRAFT dihapus dari 8 halaman (teks final); bagian "Catatan Sebelum Menekan Terbitkan" dihapus dari artikel Seha "Penguatan Layanan Primer hingga Imunisasi Heksavalen..." saja; Fakta dengan `opini_unverified` berlabel "Fakta · Belum terverifikasi".

### Berkas baru
- `app/services/opini/uiux_fixes.rb`: kerangka `Opini::UiuxFixes` (daftar `STEPS`, mode dry-run, mode status, log Indonesia per langkah). Langkah UX1: `strip_draft_banners`, `strip_seha_internal_note`. Fase UX2 dan seterusnya menambah langkah ke `STEPS`.
- `lib/tasks/opini_uiux.rake`: `opini:uiux:apply` (dry-run lewat `opini:uiux:apply[dry_run]` atau `DRY_RUN=1`) dan `opini:uiux:status`.
- Spec: `spec/services/opini/uiux_fixes_spec.rb`, `spec/tasks/opini_uiux_spec.rb`, `spec/helpers/opini/article_kinds_helper_spec.rb`.

### Berkas fork yang diubah (bukan inti Forem)
- `app/services/opini/setup.rb`: konstanta `DRAFT_BANNER` dihapus dan `page_body` tidak lagi memasang banner. `MANAGED_MARKER` tetap, jadi page yang sudah diedit admin (tanpa penanda) tidak ditimpa. Konstanta banner dipindah ke `UiuxFixes` hanya untuk mencocokkan baris yang dihapus.
- `lib/tasks/opini_{badges,curation,programs}.rake`: teks `desc` tidak menyebut DRAFT.
- `app/helpers/opini/article_kinds_helper.rb`: `opini_kind_label` memakai locale `opini.kinds.label_unverified` dan kelas `opini-kind--unverified` untuk Fakta dengan `opini_unverified`. Tetap satu `span`.
- `app/helpers/opini/home_helper.rb` (`opini_load_stories`): `select(:opini_kind)` menjadi `select(:opini_kind, :opini_unverified)`. Tanpa ini kartu beranda memuat kolom parsial dan label unverified tidak muncul (ditemukan lewat spec).
- `app/assets/stylesheets/opini/_kinds.scss`: modifier `&--unverified` (warna hangat netral yang sudah dipakai `--pengalaman`, kontras AA, `overflow-wrap: anywhere` supaya wrap di kartu sempit).
- `config/locales/opini/kinds.{id,en,fr,pt}.yml`: kunci `label_unverified`.

### Berkas inti Forem
Tidak ada yang disentuh. View (`_card`, `_kicker`, `_hero_pick`, `articles/show`) tidak diubah karena semuanya memanggil `opini_kind_label`.

### Langkah rake
- `strip_draft_banners`: untuk 8 slug (`about`, `code-of-conduct`, `terms`, `privacy`, `contact`, `kriteria-kurasi`, `program-topik`, `lencana-penulis-terpercaya`; `Page` dengan `subforem_id` nil) hanya baris banner persis yang dihapus (toleran spasi akhir dan baris kosong sesudahnya). Disimpan dengan `page.save!` supaya `processed_html` dirender ulang dan `bust_cache` Page berjalan. Page tidak ada: dilewati dengan pesan.
- `strip_seha_internal_note`: artikel terbit milik user `seha` dengan slug berawalan `penguatan-layanan-primer-hingga-imunisasi-heksavalen`. Heading level apa pun (boleh `*Terbitkan*`, `**Terbitkan**`, atau polos) yang diawali "Catatan Sebelum Menekan" dihapus sampai heading berikutnya dengan level sama atau lebih tinggi (atau akhir dokumen), beserta pemisah `---` mandiri tepat di atasnya. `---` yang menjadi garis bawah heading setext atau penutup front matter tidak dihapus; heading di dalam blok kode diabaikan. `published_at` dan `edited_at` dicatat sebelum `save!` dan dipulihkan dengan `update_columns` bila berubah (di kode saat ini tidak berubah), semuanya di dalam satu transaksi. Jika judul, tag, atau status terbit berubah setelah `save!` (front matter lama di body menimpa kolom), transaksi dibatalkan dan dicatat GAGAL tanpa menyimpan. `Article#bust_cache` (after_save) membersihkan cache artikel. Teks lengkap yang dihapus dan jumlah barisnya dicetak di dry-run dan apply (untuk audit/pemulihan manual); dry-run tidak menyimpan. Artikel lain tidak disentuh. Perhatian: isi di bawah catatan tanpa heading (mis. bio penutup) ikut terhapus sampai heading berikutnya; periksa log dry-run.
- Kedua langkah idempoten: jalankan kedua kali menghasilkan "tidak ada perubahan".

### Urutan deploy
1. Deploy kode (staging).
2. `bin/rails 'opini:uiux:apply[dry_run]'` lalu periksa log (halaman dan potongan teks yang akan dihapus).
3. `bin/rails opini:uiux:apply`.
4. Opsional: `bin/rails opini:uiux:status` memastikan tidak ada yang tersisa.
Rollback konten: tidak ada otomatis; banner dapat ditambahkan manual lewat Admin > Pages, dan teks artikel lewat riwayat/backup DB. Catatan: `opini:setup` pada page ber-`MANAGED_MARKER` menulis ulang isi dari `PageContent` tanpa banner, jadi banner tidak kembali.

### Cache label (UX-02)
Label dirender di fragment beranda yang berkunci waktu (kartu feed 90 detik, hero dan "diangkat kembali" `HERO_TTL`, sidebar 10 menit), bukan per artikel. Setelah deploy, fragment lama kedaluwarsa sendiri sesuai TTL tanpa purge manual. Halaman artikel tidak memakai fragment untuk label; edge cache mengikuti purge artikel saat `opini:uiux:apply` menyimpan atau saat TTL habis. Peralihan `opini_unverified` oleh penulis memperbarui `updated_at` dan memicu purge artikel seperti biasa. Blok Sumber (peringatan "belum terverifikasi") tidak diubah.

### Risiko
- Penulis yang mengubah `opini_unverified` melihat label kartu beranda berubah paling lambat setelah TTL fragment (sampai 10 menit).
- Label lebih panjang di kartu sempit: dibungkus (wrap), tidak overflow.
- Langkah artikel bergantung pada username `seha` dan awalan slug; bila slug berubah, langkah melaporkan "artikel tidak ditemukan" dan tidak melakukan apa pun.
- `save!` pada artikel menjalankan validasi model (termasuk validasi F12). Bila gagal, langkah mencatat GAGAL dan melanjutkan.

### Hasil tes
- `bundle exec rspec spec/services/opini/uiux_fixes_spec.rb spec/tasks/opini_uiux_spec.rb`: 26 contoh, 0 gagal (di antaranya idempotensi, dry-run, status, subforem lain, heading di tengah/akhir, setext, front matter, blok kode).
- `bundle exec rspec spec/helpers/opini spec/requests/opini/article_kinds_spec.rb`: 28 contoh, 0 gagal (fakta+unverified, fakta terverifikasi, jenis lain, tanpa jenis, flag mati).
- `bundle exec rspec spec/services/opini spec/helpers/opini spec/tasks/opini_uiux_spec.rb spec/tasks/opini_programs_spec.rb spec/tasks/opini_curation_spec.rb spec/tasks/opini_badges_spec.rb spec/i18n_spec.rb`: 369 contoh, 0 gagal.
- `bundle exec rspec spec/requests/opini spec/requests/stories spec/requests/stories_index_spec.rb spec/requests/stories_show_spec.rb spec/requests/articles_spec.rb`: 518 contoh, 0 gagal.
- `bundle exec rubocop` pada berkas Ruby/Rake baru atau diubah: 0 offense. `yarn build` lulus. ERB tidak diubah, jadi erb_lint tidak diperlukan.

## UX2 - Bahasa, footer, dan identitas (UX-05a, UX-06a..e, T-08, T-09, label "Dukung tulisan ini")

Keputusan user: atribusi Forem di footer dipertahankan dan hanya diperkecil (AGPL); istilah tunggal "Pedoman Komunitas"; tombol "Dorong" menjadi "Dukung tulisan ini"; identitas visual tidak berubah.

### Berkas baru
- `app/views/pages/faq.id.html.erb`: halaman /faq berbahasa Indonesia (judul "Pertanyaan Umum", satu kalimat pengantar, enam tautan: /about, /code-of-conduct, /contact, /terms, /privacy, /report-abuse). `faq.en/fr/pt` tidak diubah. Bila admin membuat Page berslug `faq`, controller tetap memakai Page itu.
- `docs/microcopy-id.md`: kamus istilah baku dan aturan nada (T-08).
- `spec/requests/opini/ux2_language_spec.rb`: 18 contoh (tanggal, time_ago, faq, masuk/daftar, istilah, username).

### Berkas fork yang diubah
- `app/services/opini/uiux_fixes.rb`: LANGKAH baru `rename_pedoman` (lihat bawah). `app/services/opini/setup.rb`: judul Page dan aturan `LOCALIZED_NAV_LINKS` menjadi "Pedoman Komunitas"; `PAGES["code-of-conduct"]` punya `legacy_title`, dan `upsert_nav` menerima `legacy_name:` supaya tautan lama dipakai ulang (tidak ganda sebelum `opini:uiux:apply` dijalankan).
- `app/assets/stylesheets/opini/_home.scss`: UX-06a, selektor `body:has(.opini-channel-bar) .crayons-footer #footer-container > div.fs-s > p`: 0.75rem, jarak rapat, garis pemisah. Teks dan semua tautan tetap. Warna memakai `--base-70`, bukan `--base-60`: base-60 (#717171) hanya 4.3:1 terhadap latar footer terang (di bawah AA 4.5:1); base-70 6.4:1 (terang) dan 9.8:1 (gelap). Footer view tidak disentuh.
- `app/javascript/profilePreviewCards/UserMetadata.jsx` dan `app/javascript/previewCards/feedPreviewCards.jsx`: tanggal "Joined" di kartu pratinjau profil memakai `document.documentElement.lang` lebih dulu, baru `navigator.language` (tidak ada 'en' hardcode, tetapi peramban berbahasa Inggris memunculkan bulan Inggris di halaman Indonesia). Label "Joined" pada kartu itu masih Inggris (bawaan upstream), ditunda.

### Berkas inti Forem yang disentuh (komentar "Fork Opini Portal (UX2)")
- `app/views/devise/registrations/new.html.erb`, `devise/confirmations/new.html.erb`, `devise/invitations/edit.html.erb`: `title` hardcode Inggris menjadi `t("views.auth.page_title.*")`. Dampak merge: satu baris per berkas; konflik hanya bila upstream mengubah baris `title`.
- `app/validators/cross_model_slug_validator.rb` (`correct_format?`): username `User` yang formatnya salah memakai pesan `validators.cross_model_slug_validator.is_invalid_username` (id: "hanya boleh berisi huruf, angka, dan garis bawah (_), tanpa spasi"). Organisasi, Page, dan lainnya tetap memakai `is_invalid`. Dipilih daripada mengubah `is_invalid` global agar pesan Page/organisasi tidak salah. Dampak merge: satu blok kecil di satu metode.
- Locale: `en/fr/pt` mendapat kunci baru agar `spec/i18n_spec.rb` lulus (`datetime.distance_in_words`, `time.am/pm`, `helpers.label.user.{password,password_confirmation,remember_me}`, `activerecord.attributes.user.*`, `validators...is_invalid_username`, `views.auth.page_title.*`). Teks en/fr/pt untuk judul auth tetap Inggris (fallback bawaan).

### Perubahan locale `id` (tanpa kode)
- UX-05a: `date` (hari, bulan, singkatan Jan..Des, order, formats), `time.am/pm`, `datetime.distance_in_words` (tanpa "lalu"). `distance_in_words_ago` tidak berubah. Efek: `l(date, format: "%-d %b %Y")` menjadi "6 Des 2026"; header artikel `local_date` "9 Des" dan "Diedit pada 6 Des"; profil "Bergabung pada 6 Des 2026"; kartu `opini_card_time` "sekitar 2 jam lalu" atau "5 Des 2026"; `time_ago_in_words` tidak jatuh ke Inggris.
- Label tombol boost: `views.articles.boost.label/aria_label` = "Dukung tulisan ini" (tidak ada "Dorong" lain untuk boost; satu sisanya hanya contoh teks admin di `lib/id.yml`).
- UX-06c: label "Kata sandi", "Ingat saya", "Konfirmasi kata sandi" lewat `helpers.label.user.*` (dipakai `f.label`) dan `activerecord.attributes.user.*` (nama atribut di pesan galat, mis. "Nama pengguna"). Judul halaman daftar "Selamat datang!", "Konfirmasi email Anda", "Atur kata sandi untuk bergabung". Teks isi halaman konfirmasi/undangan yang masih Inggris hardcode (mis. "Great! Now confirm your email address.") di luar lingkup, ditunda.
- UX-06d: `week_short` "7 hr", `month_short` "30 hr".
- UX-06e: semua "Kode Etik"/"kode etik" di locale `id` menjadi "Pedoman Komunitas" (articles, users, comments, main, moderations, helpers, devise, admin); label feedback dan tautan "Baca ... selengkapnya" mengikuti. Isi badan Page (`page_content.rb`) tidak diubah (teks final), jadi judul `# Pedoman Komunitas & Komentar <nama>` di dalam badan halaman tetap sampai pemilik portal mengubahnya. Widget "Pedoman Komentar" tidak diubah.
- T-09: pesan username salah (mis. "elon m") menjadi "Nama pengguna hanya boleh berisi huruf, angka, dan garis bawah (_), tanpa spasi". Catatan akurasi: regex bawaan juga mengizinkan tanda hubung dan hanya huruf kecil; pesan mengikuti teks keputusan, bisa disesuaikan.

### Langkah rake `rename_pedoman` (tambahan pada `opini:uiux:apply`)
Page `code-of-conduct` (subforem nil) berjudul "Pedoman Komunitas & Komentar" diganti menjadi "Pedoman Komunitas" lewat `save!` (cache Page dibersihkan). NavigationLink bernama lama dengan url `/code-of-conduct` atau URL absolut lokal diganti namanya (record yang ada, tidak ada tautan baru). Bila tautan bernama baru sudah ada di subforem yang sama, tautan lama dihapus supaya tidak ganda. Badan Page tidak disentuh. Dry-run dan `status` melaporkan tanpa menyimpan; run kedua "tidak ada perubahan".

### Urutan deploy
1. Deploy kode staging dan bangun ulang aset (SCSS dan JS berubah). Cache edge halaman akan kedaluwarsa sendiri sesuai TTL.
2. `bin/rails 'opini:uiux:apply[dry_run]'`, periksa log `rename_pedoman`.
3. `bin/rails opini:uiux:apply`.
4. `bin/rails opini:uiux:status` memastikan tidak ada yang tersisa.
`opini:setup` yang dijalankan sebelum langkah 3 memakai ulang tautan lama (tidak ganda). Rollback: ganti nama manual lewat Admin > Pages dan Navigation Links.

### Risiko
- Tanggal Indonesia berlaku global untuk locale `id` (email, admin, JSON). Format yang dipakai API (`json`, `github`) ikut bulan Indonesia bila dirender di locale `id`; cek bila ada klien yang mem-parse teks tanggal.
- Atribut `activerecord.attributes.user.*` mengubah nama atribut di pesan galat User untuk en/fr/pt juga (en tetap sama; fr/pt kini berbahasa lokal).
- Kunci `distance_in_words` en identik dengan bawaan Rails (hanya agar spec i18n lulus).

### Hasil tes
- `bundle exec rspec spec/services/opini spec/helpers/opini spec/tasks/opini_uiux_spec.rb spec/tasks/opini_programs_spec.rb spec/tasks/opini_curation_spec.rb spec/tasks/opini_badges_spec.rb spec/i18n_spec.rb spec/validators spec/requests/opini/ux2_language_spec.rb`: 443 contoh, 0 gagal.
- `bundle exec rspec spec/requests/opini spec/requests/stories spec/requests/stories_index_spec.rb spec/requests/stories_show_spec.rb spec/requests/articles_spec.rb spec/requests/pages_spec.rb spec/requests/registrations_spec.rb spec/models/user_spec.rb`: 1031 contoh, 0 gagal.
- Catatan pra-ada: `spec/validators/cross_model_slug_validator_spec.rb` gagal bila dijalankan setelah request spec yang menetapkan locale `id` (mis. `report_abuse_spec.rb`) karena `I18n.locale` bocor antarspec; spec baru memakai `around` dengan `I18n.with_locale` agar tidak menambah kebocoran.
- `yarn jest app/javascript/profilePreviewCards app/javascript/previewCards`: 5 lulus, 0 gagal. `yarn build` lulus; SCSS dikompilasi (selektor footer terverifikasi di `views.css`). `bundle exec erb_lint` pada 4 ERB: bersih. `bundle exec rubocop` pada berkas Ruby baru/diubah: 0 offense baru (1 offense lama `Performance/StringIdentifierArgument` di `cross_model_slug_validator.rb:47`, tidak diubah).

## UX3 - Beranda dan kanal: penemuan konten (UX-03a/b/c, UX-04a, T-02, T-06)

Keputusan user: kanal kosong tetap di navigasi dan menampilkan empty state dengan ajakan menulis; tab Pilihan disembunyikan selama belum ada artikel Pilihan; tautan footer ganda "Hiburan & Sport" dihapus (kanonik "Hiburan & Komunitas" dipertahankan); identitas visual tidak berubah.

### Berkas baru
- `app/views/opini/tags/_empty.html.erb`: empty state kanal (judul, ajakan, tombol "Tulis di kanal ini" ke `/new/<kanal>`, maks 4 kanal lain yang punya tulisan).
- `app/assets/stylesheets/opini/_channels.scss` (diimpor di `views.scss`): gaya empty state, penyembunyi indikator "Memuat" saat kanal kosong (`:has`), kalimat ajakan sidebar kanal. Hanya token tema Forem, tanpa warna baru.
- `spec/requests/opini/ux3_discovery_spec.rb` (14 contoh).

### Berkas opini yang diubah
- `app/services/opini/home/queries.rb`: `displayed_ids` (ID hero + Diangkat Kembali, Rails.cache, TTL `HERO_TTL`, kunci memuat `Opini::Curation.cache_token`), `feed_ids` mengurangi ID tampil HANYA di halaman 1 tab Terbaru/Terpopuler setelah hasil cache diambil (halaman 2 dst dan tab Pilihan tidak berubah; offset tidak bergeser sehingga tanpa celah; bila hasil habis terkurangi, daftar asli dipakai; `has_next` tidak diubah), `popular_week_ids` mengambil `limit + jumlah hero` lalu membuang hero dan memotong ke `limit`, `featured_any?` (cache `HERO_TTL`), `channel_empty?` (cache 5 menit), `other_channels`.
- `app/helpers/opini/home_helper.rb`: `opini_channel_empty?(tag)` (aktif hanya bila flag `opini_home` menyala dan tag kanal resmi).
- `app/views/opini/home/_feed_tabs.html.erb`: tab Pilihan tersembunyi bila `featured_any?` false (tetap tampil saat `?filter=pilihan` dibuka, pesan kosong lama tetap tampil).
- `app/views/opini/home/_sidebar_channels.html.erb` (T-06): kanal bernilai 0 di 7 dan 30 hari disembunyikan; semua 0 => satu kalimat ajakan (`views.opini.sidebar.channels_none`).
- `app/views/opini/home/_sidebar.html.erb`: kunci fragment sidebar memakai `opini_curation_cache_key` (bukan `opini_cache_key`) agar "Terpopuler" ikut ter-bust saat hero berubah lewat kurasi.
- `app/services/opini/uiux_fixes.rb`: LANGKAH `remove_duplicate_hiburan_nav` dan `link_help_pages`. `app/services/opini/setup.rb`: `report_duplicate_channel_links` (hanya melapor tautan kanal ganda; tidak membuat ulang "Hiburan & Sport" karena upsert hanya nama kanonik).
- Locale: `config/locales/views/opini/{id,en,fr,pt}.yml` (`channel_empty.*`, `sidebar.channels_none`); `views/tags/id.yml` `sidebar.guidelines` menjadi "Panduan pengiriman tulisan".

### Berkas inti Forem yang disentuh (dengan komentar "Fork Opini Portal (UX3)")
- `app/views/stories/tagged_articles/index.html.erb`: satu cabang `elsif opini_channel_empty?(@tag)` di `#substories` yang me-render `opini/tags/empty`. Perilaku kanal berisi tidak berubah. Dampak merge: kecil (satu baris + satu cabang).
- `app/views/stories/tagged_articles/_sidebar.html.erb`: kondisi blok "Tulisan #tag yang lebih lama" + nomor halaman ditambah `&& !opini_channel_empty?(@tag)`. Dampak merge: kecil (satu kondisi).

### Langkah rake baru (tambahan pada `opini:uiux:apply`)
- `remove_duplicate_hiburan_nav` (UX-03c): hapus NavigationLink "Hiburan & Sport" dengan url `/t/hiburan` atau URL absolut lokal HANYA bila ada "Hiburan & Komunitas" dengan url dan subforem yang sama; bila kanonik tidak ada, dilewati (tidak ada yang dihapus). Tautan kanonik tidak pernah disentuh.
- `link_help_pages` (T-02): tambah NavigationLink section `other`, `display_to: all`, posisi setelah posisi terbesar di section itu, ikon twemoji, judul dari `Page#title`, untuk Page yang ADA: `/kriteria-kurasi`, `/program-topik`, `/lencana-penulis-terpercaya`. Dilewati bila Page tidak ada atau tautan (url relatif atau absolut) sudah ada.
- Setelah perubahan nyata: `Rails.cache.delete("navigation_links")` (+ varian signed/subforem), `admin_action_taken_at` diperbarui, dan edge purge key `navigation_links`. Dry-run dan `status` tidak mengubah apa pun. Run kedua: "tidak ada perubahan".

### Urutan deploy
1. Deploy kode staging dan bangun ulang aset (SCSS berubah).
2. `bin/rails 'opini:uiux:apply[dry_run]'`, periksa log `remove_duplicate_hiburan_nav` dan `link_help_pages`.
3. `bin/rails opini:uiux:apply`.
4. `bin/rails opini:uiux:status` memastikan tidak ada yang tersisa.
5. Cek halaman: beranda (tab Pilihan hilang bila belum ada Pilihan, hero tidak diulang di feed/sidebar, sidebar kanal tanpa baris nol), `/t/opini`, `/t/nasional`, `/t/budaya`, `/t/perjalanan` (empty state), footer (satu tautan Hiburan, tiga tautan bantuan program).
Rollback: tambah kembali NavigationLink lewat Admin > Navigation; kode: revert commit.

### Catatan cache dan risiko
- Tab Pilihan muncul kembali setelah ada Pilihan paling lambat `HERO_TTL` (5 menit) karena Pilihan lewat kurasi F8 mem-bust token kurasi (kunci `featured-any` memakainya), sedangkan penandaan `featured` lewat admin Forem hanya menunggu TTL. Edge cache beranda (60 detik) menambah jeda kecil.
- Feed fragment (90 detik) bisa menampilkan hero lama sebentar bila hero berubah tanpa token kurasi (flag kurasi mati); sinkron kembali dalam 90 detik.
- Empty state kanal ikut cache edge halaman tag (24 jam, di-purge saat tulisan terbit di tag itu lewat surrogate key tag); daftar "Baca kanal lain" bisa tertinggal sampai purge berikutnya atau TTL.
- Halaman 1 feed bisa berisi kurang dari 18 kartu karena hero dikurangi; "Muat lagi" tetap benar karena offset halaman 2 tidak digeser.
- Spec lama yang mengunci perilaku lama diperbarui: `spec/requests/opini/home_spec.rb` (tab Pilihan perlu artikel featured, jumlah kartu halaman 1, baris kanal sidebar, Rails.cache di spec cache hit) dan `spec/services/opini/home/queries_spec.rb` (stub `displayed_ids` untuk spec pagination/popular murni).
- Verifikasi orkestrator (setelah interupsi): `yarn build` lulus dan `RAILS_ENV=test bin/rails assets:precompile` lulus; CSS terkompilasi `public/assets/views-*.css` memuat aturan `.opini-channel-empty`. Berkas sementara `.sass-cache/` dari precompile dihapus dan tidak di-commit.

### Hasil tinjauan kode (reviewer terpisah)
Tidak ada temuan Critical. Ditindaklanjuti: empty state juga tampil bila daftar halaman 1 tanpa filter waktu kosong walau kanal punya tulisan di luar jendela/skor feed (`listing_blank:`); `rename_pedoman_link` memakai `navigation_changed!` (cache footer + edge purge seragam); pesan `opini:setup` untuk tautan ke url kanal dengan nama berbeda dibuat netral. Diterima/dicatat: `displayed_ids` dan fragment hero punya TTL sama tetapi fase beda, jadi saat hero berubah tanpa token kurasi (Pilihan lewat admin Forem) bisa ada duplikat/pengurangan salah sementara maksimal sekitar 5 menit; sidebar Terpopuler membuang ID hero juga di halaman 2+ (daftar sedikit lebih pendek, tak berbahaya); `link_help_pages` akan menambah tautan lagi bila admin sengaja menghapusnya lalu `opini:uiux:apply` dijalankan ulang (hapus Page-nya bila memang tidak ingin ditautkan); perubahan huruf besar "Panduan pengiriman tulisan" bersifat kosmetik.

### Ditunda
- Tab Pilihan di profil penulis; label hero fallback ("Terpopuler pekan ini" saat hero tanpa Pilihan); kartu editorial di halaman kanal; dedup sidebar penulis/Top Rated terhadap hero; empty state untuk halaman kanal dengan filter waktu kosong (`/t/<kanal>/top/week`) pada kanal berisi.

### Hasil tes
- `bundle exec rspec spec/requests/opini spec/services/opini spec/helpers/opini spec/requests/stories* spec/i18n_spec.rb spec/tasks/opini* spec/requests/articles_spec.rb spec/requests/tags_spec.rb`: 989 contoh, 0 gagal.
- `bundle exec rubocop app/services/opini app/helpers/opini spec/services/opini spec/tasks/opini_uiux_spec.rb spec/requests/opini`: 89 berkas, 0 offense. `bundle exec erb_lint` pada 6 ERB: bersih. `yarn build`: lulus.

## UX4 - Halaman baca artikel (UX-05b, UX-05c, T-03, T-04, T-05, T-07)

Semua perubahan di balik flag `opini_article` (halaman baca) dan `opini_home` (kartu kanal). Tidak ada perubahan data DB dan tidak ada langkah baru di `opini:uiux:apply`.

### Berkas baru
- `app/views/opini/articles/_dek.html.erb`, `_breadcrumb.html.erb`, `_share_jump.html.erb`, `app/views/opini/tags/_stories.html.erb`.
- `spec/requests/opini/ux4_reading_spec.rb` (22 contoh).

### Berkas opini yang diubah
- `app/helpers/opini/reading_helper.rb` (dek, Diperbarui, breadcrumb + JSON-LD, tautan jejaring), `app/helpers/opini/home_helper.rb` (`opini_channel_cards?`, `opini_channel_next_path`), `app/services/opini/channels.rb` (`official?`).
- `app/views/opini/articles/_share.html.erb` (varian header dihapus, `id="bagikan"`, tombol X/Facebook/LinkedIn), `_kicker.html.erb` (local `show_channel`).
- `app/assets/stylesheets/opini/_article.scss`, locale `config/locales/views/opini/{id,en,fr,pt}.yml`.
- `spec/requests/opini/article_spec.rb` disesuaikan (satu blok bagikan, kanal di breadcrumb).

### Berkas inti Forem yang disentuh (semua bertanda "Fork Opini Portal (UX4)")
| Berkas | Perubahan | Alasan | Dampak merge |
| --- | --- | --- | --- |
| `app/views/articles/show.html.erb` | render breadcrumb (+ kicker tanpa badge kanal), dek, tombol "Bagikan" menggantikan blok bagikan header; cabang "Diperbarui" untuk `opini_article` | titik render halaman baca editorial (sudah disentuh F3/F12) | kecil; 3 titik di header |
| `app/views/stories/tagged_articles/_main_feed.html.erb` | cabang `opini_channel_cards?` ke `opini/tags/stories`, sisanya identik | T-07 | konflik bila upstream mengubah berkas ini (isi 4 baris) |
| `app/views/stories/tagged_articles/index.html.erb` | `data-disable-infinite-scroll` juga true untuk kanal resmi; placeholder `#loading-articles` tidak dirender | feed JS pengguna masuk memakai kartu forum `buildArticleHTML`, bercampur dengan kartu editorial bila tidak dimatikan | 2 baris |
| `app/controllers/stories/tagged_articles_controller.rb` | `opini_channel_cards?` (memoized); ukuran halaman 15 (bukan 5) dan jendela 3 bulan halaman 1 berlaku juga untuk pengguna masuk di kanal resmi | tanpa infinite scroll, pengguna masuk butuh halaman penuh dan daftar sama dengan pengunjung (cache edge vary X-Loggedin; hindari scan penuh hotness_score) | 3 baris |

### Keputusan (konservatif; pertanyaan di bawah)
- **Dek**: tampil bila `description` ada, tidak kosong, dan bukan hasil otomatis. Deteksi otomatis (`Opini::ReadingHelper#opini_article_dek`): setelah squish dan membuang elipsis akhir ("..." atau "…"), description adalah awalan teks body (`Article#body_text`, sumber yang sama dengan `processed_description`), atau sama dengan kalimat cadangan "Tulisan oleh <nama>" di salah satu locale. Konsekuensi: description penulis yang kebetulan sama dengan awal paragraf pertama disembunyikan (dek akan mengulang isi). Teks di-escape oleh ERB.
- **Bagikan**: satu area di footer (`#bagikan`: WhatsApp, Salin tautan dengan `role=status aria-live=polite` "Tautan disalin", X, Facebook, LinkedIn; tanpa Telegram). Header hanya tautan kecil "Bagikan" ke `#bagikan` (tanpa `navigator.share`; anchor sudah cukup dan tanpa JS). URL pakai `article_url` (kanonik), `target=_blank`, `rel="noopener noreferrer"`, `aria-label`. Menu bawaan di dropdown "..." kiri tidak diubah dan tidak disembunyikan: ia di balik tombol, bukan tombol terlihat ganda. Tidak ada elemen fixed baru. Tombol reaksi/boost tidak disentuh.
- **Diperbarui**: `Diperbarui <time datetime=ISO8601>6 Des 2026</time>`, hanya bila `should_show_updated_on?` (bawaan) dan `edited_at - published_at > 1 jam`. Teks dari `views.opini.article.updated_html`; format tanggal dari `views.opini.card.date_format` (bulan Indonesia, UX2). Halaman bawaan (flag mati) tetap "Diedit pada".
- **Breadcrumb**: Beranda > Kanal (tautan `/t/<kanal>`) > judul (`aria-current="page"`, tidak ditautkan, disembunyikan di layar < 640px). Badge kanal di kicker dihapus supaya kanal tidak tampil dua kali (kicker tetap memuat label kurasi, jenis tulisan, estimasi baca). Tanpa kanal resmi: Beranda > judul. JSON-LD `BreadcrumbList` memakai `json_escape(to_json)` dan hanya untuk pengunjung keluar bukan navigasi InstantClick (pola sama dengan JSON-LD artikel). Tanpa data per pengguna.

### Hasil T-07 (halaman kanal): DIIMPLEMENTASIKAN
Bukti kelayakan: satu titik render (`_main_feed`), `@stories` sudah `ArticleDecorator` dengan kolom yang dibutuhkan kartu, `opini_render_cards` bebas data per pengguna, `page` termasuk param aman Fastly. Risiko utama (feed JS pengguna masuk di `app/assets/javascripts/initializers/initScrolling.js`, `buildArticleHTML`) ditutup dengan `data-disable-infinite-scroll="true"` (dibaca di `initScrolling.js:725`) sehingga tidak ada kartu forum yang ditempel. Cakupan: hanya kanal resmi `Opini::Channels` dan hanya saat `opini_home` menyala; tag lain dan flag mati tetap kartu forum. Halaman 1 + tautan "Lihat tulisan lainnya" (`/t/<kanal>/page/N`; dengan filter waktu `?page=N`), empty state UX3 tetap. Total inti: sekitar 13 baris di 3 berkas (melebihi "1-2 berkas" karena controller perlu jumlah/jendela yang sama; dibenarkan di tabel).
Risiko/keterbatasan: (1) bila jumlah tulisan tepat kelipatan 15, tombol terakhir mengarah ke halaman kosong (tidak ada hitung total di jalur ini); (2) pengunjung keluar masih melihat daftar angka halaman bawaan di sidebar di samping tombol "Lihat tulisan lainnya"; (3) `/latest` dan `/top/week` ikut kartu editorial; (4) halaman mengubah ukuran per halaman pengguna masuk dari 5 ke 15 hanya pada kanal resmi.

### Cache
Tidak ada `current_user`/`session_current_user_id` baru. Breadcrumb, dek, bagikan, kartu kanal identik untuk semua penonton (vary X-Loggedin hanya mengubah JSON-LD, pola bawaan). Param `page` ada di `safe_params_list.vcl`.

### Urutan deploy
1. Deploy kode staging; bangun ulang aset (SCSS berubah). Tanpa rake baru, tanpa migrasi.
2. Purge cache edge halaman artikel dan tag (atau tunggu TTL; purge otomatis hanya saat artikel terbit/diedit).
3. Cek: satu artikel dengan dek, breadcrumb, tombol Bagikan menuju footer; `/t/opini`, `/t/nasional` (kartu editorial, "Lihat tulisan lainnya"), tag bebas (kartu forum).
Rollback: matikan flag `opini_home` (kartu kanal) / `opini_article` (halaman baca), atau revert commit.

### Pertanyaan keputusan untuk user
1. Dek: sembunyikan description yang sama dengan awal body (sekarang) atau selalu tampilkan bila penulis mengisi?
2. Menu bagikan bawaan di dropdown kiri (X/LinkedIn/Facebook/Mastodon): biarkan (sekarang) atau sembunyikan lewat CSS?
3. Telegram di area bagikan: perlu?
4. Kartu editorial untuk tag non-kanal (tag bebas): tetap kartu forum (sekarang)?

### Hasil tinjauan kode (reviewer terpisah)
Tidak ada Critical. Ditindaklanjuti: pengguna masuk di kanal resmi kini memakai jendela 3 bulan yang sama dengan pengunjung (daftar sama, tanpa scan penuh); tautan halaman berikutnya memakai bentuk kanonik `/page/N`; `aria-label` tombol Bagikan fr/pt memuat teks terlihat; URL X memakai `x.com/intent/post`. Diterima/dicatat: butir 1-2 di "Risiko/keterbatasan"; heuristik dek (di atas).

### Hasil tes
- `bundle exec rspec spec/requests/opini/ux4_reading_spec.rb`: 22 contoh, 0 gagal.
- Regresi: `bundle exec rspec spec/requests/opini spec/helpers/opini spec/services/opini spec/i18n_spec.rb spec/tasks/opini* spec/requests/articles_spec.rb spec/requests/stories_show_spec.rb spec/requests/stories_index_spec.rb spec/requests/tags_spec.rb spec/requests/stories`: 1000 contoh, 0 gagal.
- `bundle exec rubocop` pada berkas helper/service/controller/spec yang diubah: 0 offense. `bundle exec erb_lint` pada 9 ERB: bersih. `RAILS_ENV=test bin/rails assets:precompile`: lulus (`public/assets` dihapus; tidak di-track). `yarn build`: tidak perlu (tidak ada JS yang disentuh).

## UX5 - Profil dan alur kontributor

Fase UX5 dari `docs/rencana-uiux.md` (UX-07 dan sisa terjemahan/pesan). Tidak ada migrasi. Satu langkah data baru di `opini:uiux:apply`.

### Berkas baru
- `app/views/opini/profile/_owner_prompt.html.erb`: tautan "Lengkapi bio Anda" (ke `/settings/profile`), dirender tersembunyi (`hidden`, `data-opini-owner-id`).
- `spec/requests/opini/ux5_translations_spec.rb`: konfirmasi email, ubah sandi, mailer devise, kunci `core.joined`.

### Temuan UX-07 dan keputusan cache
- Halaman profil (`opini/profile/show`) di-cache di edge (vary `X-Loggedin`, bukan per pengguna), begitu juga halaman artikel. Server TIDAK boleh tahu siapa pemiliknya. Pilihan paling sederhana dan aman: ajakan dirender tersembunyi dan identik untuk semua penonton, lalu `app/javascript/packs/opiniArticle.js` (`revealOwnerPrompts`) menampilkannya bila `document.body.dataset.user.id` sama dengan `data-opini-owner-id`. Pack ini sudah dimuat di profil dan artikel, jadi tidak ada pack baru. Aman untuk InstantClick: fungsi dijalankan tiap eksekusi pack, listener klik lama tetap terikat sekali. Tanpa JS atau bagi pengunjung: ajakan tetap tersembunyi.
- Pengunjung kini melihat fallback "Penulis belum menambahkan bio." (teks sekunder, `.opini-profile__bio--empty`) di header profil; tab Tentang dan kotak penulis artikel sudah punya fallback sebelumnya.
- Profil berbio tidak berubah (tidak ada fallback, tidak ada ajakan).
- CSS: `app/assets/stylesheets/opini/_profile.scss` (modifier `--empty`, `.opini-owner-prompt`). Identitas visual tidak diubah.

### Audit alur menulis (tugas 2)
Editor (`app/javascript/article-form`, `opini/*`) tidak diubah: panduan jenis tulisan/sumber F12 (`ArticleKinds`, `OpiniFields`, `ReviewBanner`) tetap ada dan Jest terkaitnya lulus. Pemeriksaan ini tidak menemukan microcopy Inggris baru di locale `id` pada alur menulis/publish (pemeriksaan sebatas telaah berkas; tanpa browser). Perubahan JS besar tidak dilakukan.

### Terjemahan sisa
- `devise/confirmations/new`, `devise/invitations/edit`, `devise/passwords/edit`, serta mailer devise `confirmation_instructions` dan `reset_password_instructions` (bagian HTML): teks hardcode Inggris diganti `t("views.auth.confirmation|invitation|password_edit|mailer.*")` di `config/locales/views/auth/{id,en,fr,pt}.yml` (en = teks asli). Komentar "Fork Opini Portal (UX5)" di tiap ERB. Perubahan sampingan: `!@name.include?("http")` menjadi `@name.exclude?("http")` (erb_lint Rails/NegateInclude, perilaku sama). Alamat email di kalimat "kami telah mengirim" tetap di-escape (`tag.span`).
- Label "Joined" kartu pratinjau: `UserMetadata.jsx` dan `feedPreviewCards.jsx` memakai `locale('core.joined')` (mekanisme i18n JS Forem; blok `core` sudah diekspor ke `#i18n-translations`). Kunci `core.joined` ditambah di `config/locales/{id,en,fr,pt}.yml` ("Bergabung" / "Joined" / "Inscrit le" / "Entrou em"). Format tanggal sudah memakai bahasa halaman sejak UX2.
- Pesan username: `is_invalid_username` (id) menjadi "hanya boleh berisi huruf kecil, angka, tanda hubung (-), dan garis bawah (_), tanpa spasi", sesuai regex asli `FORMAT_REGEX = /\A[0-9a-z\-_]+\z/` (huruf besar ditolak, tanda hubung diizinkan). Spec UX2 disesuaikan.

### Temuan email review berbahasa Inggris (tugas 3c)
Penyebab (dari kode): `Opini::ReviewMailer` dikirim via `deliver_later` (Sidekiq); job tidak melewati `ApplicationController#determine_locale`, sehingga `I18n.locale` = default `:en` dan subjek serta isi jatuh ke en. Perbaikan di `app/mailers/opini/review_mailer.rb` (berkas fork): `around_action :with_site_locale` membungkus aksi dengan `I18n.with_locale(Settings::UserExperience.default_locale)`, fallback `:id` bila nilai tidak dikenal. Subjek dan isi tercakup. Syarat: Settings admin "Default locale" di staging/produksi harus `id` (situs sudah tampil Indonesia, jadi seharusnya sudah). Mailer opini lain: tidak ada (`app/mailers/opini` hanya `review_mailer.rb`). RISIKO TERCATAT, tidak diubah (di luar lingkup): mailer Forem bawaan (notifikasi, `DeviseMailer`) juga berjalan di Sidekiq dengan locale `:en`, jadi terjemahan view devise di atas hanya tampil di email bila locale job `id`. Saran: satu `around_action` serupa di `ApplicationMailer` (berkas inti, perlu persetujuan).

### Langkah data baru: `rename_pedoman_heading` (di `Opini::UiuxFixes`)
- Page `code-of-conduct`: baris heading `# Pedoman Komunitas & Komentar <nama situs>` menjadi `# Pedoman Komunitas <nama situs>`. Hanya baris heading level 1 (`PEDOMAN_HEADING_PATTERN`), isi lain tidak berubah. Tautan "Lihat [Pedoman Komunitas & Komentar](/code-of-conduct)." di halaman lain (`page_content.rb`, sekitar baris 75) SENGAJA tidak diubah (di luar tugas; lihat pertanyaan). `save!` merender ulang `processed_html`. Dry-run, status, idempoten, log Indonesia (`rename_pedoman_heading: ...`).
- `Opini::PageContent.code_of_conduct` memakai heading baru untuk setup baru.

### Berkas inti Forem yang disentuh
Semua dengan komentar "Fork Opini Portal (UX5)": `app/views/devise/confirmations/new.html.erb`, `devise/invitations/edit.html.erb`, `devise/passwords/edit.html.erb`, `devise/mailer/confirmation_instructions.html.erb`, `devise/mailer/reset_password_instructions.html.erb`, `app/javascript/profilePreviewCards/UserMetadata.jsx`, `app/javascript/previewCards/feedPreviewCards.jsx`, `config/locales/{id,en,fr,pt}.yml` (satu kunci `core.joined`), `config/locales/validators/id.yml`. Dampak merge: perubahan kecil per baris; konflik hanya bila upstream mengubah teks yang sama (selesaikan dengan menjaga pemanggilan `t(...)`).

### Urutan deploy
1. Deploy kode; bangun ulang aset (SCSS dan JS berubah).
2. Pastikan Settings admin "Default locale" = `id`.
3. `bin/rails opini:uiux:apply[dry_run]`, periksa baris `rename_pedoman_heading`, lalu `bin/rails opini:uiux:apply` (kedua kali: "tidak ada perubahan"). `opini:uiux:status` melaporkan sisa.
4. Cek: profil tanpa bio (pengunjung: fallback; login sebagai pemilik: tautan "Lengkapi bio Anda"), `/confirm-email`, `/code-of-conduct` (heading), email review (subjek Indonesia).
Rollback: revert commit; heading dapat dikembalikan manual (log mencetak baris lama dan baru).

### Pertanyaan keputusan untuk user
1. Tautan "Pedoman Komunitas & Komentar" di badan halaman lain (`page_content.rb`): ikut diganti lewat langkah data berikutnya?
2. Pasang `around_action` locale situs di `ApplicationMailer` agar semua email bawaan ikut berbahasa situs?

### Hasil tes
- `bundle exec rspec spec/requests/opini spec/mailers spec/helpers/opini`: 639 contoh, 0 gagal.
- `bundle exec rspec spec/services/opini spec/tasks spec/validators spec/requests/registrations_spec.rb spec/requests/passwords_spec.rb spec/requests/stories_show_spec.rb spec/requests/user`: 682 contoh, 2 gagal (lama, `user_suggestions_spec.rb`).
- `spec/i18n_spec.rb`: 4 contoh, 0 gagal. Spec baru/ubahan (mailer, ux5, uiux_fixes, tasks, profile, article, i18n): 122 contoh, 0 gagal.
- Jest: `opiniArticle.test.js` lulus (3 contoh baru), `MinimalProfilePreviewCard` lulus. `yarn test` penuh: 45 gagal di 8 suite (ArticleCoverImage, Options, Title yang sudah dikenal, plus Article, Onboarding, ProfileForm, keyboardShortcuts, `bin/` generate-css) yang tidak menyentuh berkas UX5 (penyebab: `new URL(undefined)`, `dataset` null, dynamic import tanpa `--experimental-vm-modules`); tidak dibandingkan dengan baseline bersih karena `git stash` tidak diizinkan di sesi ini.
- `bundle exec rubocop` berkas Ruby yang diubah: 0 offense. `erb_lint`: bersih. `yarn build`: lulus. `RAILS_ENV=test bin/rails assets:precompile`: lulus (`public/assets` dihapus). ESLint tidak sempat dijalankan (perintah butuh persetujuan di sesi ini).

## UX6 - Kesiapan rilis

Fase UX6 dari `docs/rencana-uiux.md` (UX-08, T-01, T-10): aksesibilitas, performa, SEO teknis. Tidak ada migrasi. Dua langkah data baru di `opini:uiux:apply`. Dasar: pengukuran Lighthouse 12 "before" oleh orkestrator (`/workspace/uiux-a11y/before-details.txt`).

### Berkas baru
- `app/services/opini/uiux_fixes/https_assets.rb`: modul `Opini::UiuxFixes::HttpsAssets` (langkah `https_asset_urls` dan `logo_aspect_ratio`), di-include ke `Opini::UiuxFixes`.
- `app/assets/stylesheets/opini/_a11y.scss` (diimpor dari `views.scss`): garis bawah tautan dalam teks, kontras teks keterangan `/enter`, cincin fokus keyboard `opini-*`.
- `spec/requests/opini/ux6_release_spec.rb` (9 contoh).
- `docs/design-tokens.md` (T-10: token `--opini-*`, skala Forem yang dipakai, breakpoint, pedoman; tidak ada nilai diubah) dan `docs/qa-rilis.md` (checklist audit bagian 05 + tabel skor before dengan kolom after kosong untuk orkestrator).

### T-01: URL gambar http:// (penyebab = DATA, bukan ENV)
- Penyebab: `APP_PROTOCOL` dan `CARRIERWAVE_ASSET_HOST` staging sudah https, tetapi nilai yang TERSIMPAN dibuat saat situs masih http: `Settings::General` (`resized_logo`, `original_logo`, kemungkinan logo lain), `articles.main_image` artikel id 1-5, `articles.cached_user` (YAML, memuat `profile_image_url` dan `profile_image_90` avatar user 1), mungkin `social_image` dan tautan absolut di `body_markdown`.
- Langkah `https_asset_urls` (hanya jalan bila `ApplicationConfig["APP_PROTOCOL"] == "https://"`, selain itu dilaporkan "dilewati"): mengganti prefiks `http://<Settings::General.app_domain>/` menjadi `https://<app_domain>/` pada
  1. `articles.main_image`, `social_image`, `video_thumbnail_url`, `cached_user`, `cached_organization`: `UPDATE ... replace(...)` lewat `update_all` (tanpa callback, `updated_at` dinaikkan agar kunci cache fragmen berganti). `cached_user` adalah YAML berisi URL polos sehingga penggantian skema aman dan tidak perlu memuat ulang objek.
  2. `articles.body_markdown`: hanya artikel yang markdown-nya memuat http dipilih (`find_each`); markdown diganti, lalu disimpan lewat `save_without_touching_dates` (pola langkah Seha: `save!` merender ulang `processed_html`, `published_at`/`edited_at` dipulihkan, dibatalkan bila judul/tag/status ikut berubah). Artikel yang HANYA `processed_html`-nya memuat http (mis. tautan @mention lama, tanpa URL di markdown) sengaja tidak dipilih agar langkah tetap idempoten; tautan itu bukan sumber mixed content gambar. Hasil tinjauan reviewer.
  3. `Settings::General`: semua record bernilai String yang memuat URL domain sendiri (iterasi record DB, bukan daftar kunci tetap, termasuk subforem). Tidak lewat setter, jadi `resized_logo=` tidak menghitung ulang dan logo tidak diganti, hanya skema URL.
  4. `users.profile_image` bila ada yang menyimpan URL penuh (biasanya hanya nama berkas, jadi umumnya 0 baris).
  Domain lain tidak disentuh. Dry-run/status mencetak jumlah baris per model/kolom (dan ID artikel untuk body). Idempoten (kedua kali "tidak ada perubahan"). Setelah perubahan nyata: `EdgeCache::BustArticle` per artikel yang berubah, `Settings::General.clear_cache`, dan `admin_action_taken_at` dinaikkan (kunci cache halaman/footer). Cache ID beranda (`Opini::Home`) hanya menyimpan ID dan TTL singkat.
- Langkah `logo_aspect_ratio`: bila `resized_logo` ada tetapi `resized_logo_aspect_ratio` kosong (kemungkinan penyebab `style=""` dan `unsized-images` di staging, FastImage gagal saat logo diunggah lewat http), rasio diisi dari ukuran logo lewat `SafeFastImage` (timeout 5 dtk, SSRF-aman). Gagal baca: dilaporkan dan dilewati. Dry-run tidak mengambil gambar. Hanya mengisi rasio, logo tidak diganti. Urutan setelah `https_asset_urls` agar URL sudah https.
- Pencegahan regresi (hasil `rg "http://"` di `app lib config/initializers`): tidak ada kode opini yang menyimpan URL absolut dengan protokol hardcode. Kode inti yang membangun URL memakai `ApplicationConfig["APP_PROTOCOL"]` (`Html::Parser`, `MarkdownProcessor::Parser`, `URL.url`, asset host CarrierWave lokal di `config/initializers/carrierwave.rb`). Default `http://` hanya di `config/environments/production.rb` (`ENV.fetch("APP_PROTOCOL", "http://")`), `config/deploy.staging.yml`, dan `config/deploy.yml` (staging tanpa proxy SSL): catatan, TIDAK diubah (berkas inti/deploy). Syarat: ENV `APP_PROTOCOL=https://` harus tetap di Coolify supaya unggahan baru memakai https.

### Aksesibilitas (axe/Lighthouse)
| Audit | Perbaikan | Berkas |
| :--- | :--- | :--- |
| `link-name` tautan Algolia (`a.crayons-header--search-brand-indicator`) | `aria-label={locale('core.search_powered_by') \|\| 'Algolia'}` (teks id: "Didukung oleh Algolia"). Tautan tidak disembunyikan (setting `display_algolia_branding` tetap di admin; bila Algolia tidak dipakai, matikan di Settings > General). | `app/javascript/Search/SearchForm.jsx` (inti) |
| `label-content-name-mismatch` tombol ikuti (header artikel, kotak penulis, header profil, sticky nav) | `addAriaLabelToButton` kini `"<teks tombol> <nama>"`: "Ikuti X", "Ikuti balik X", "Mengikuti X" (`locale('core.*')`), "Ubah profil" untuk tombol diri sendiri. Sebelumnya bahasa Inggris tetap ("Follow user: X") sehingga tidak memuat teks terlihat "Ikuti". Tombol `+`/`✓` (gaya kecil) tetap memakai label teks (ikon). | `app/javascript/packs/followButtons.js` (inti) |
| `label-content-name-mismatch` aksi artikel (`#reaction-drawer-trigger` aria-label "reaction-drawer-trigger", `#reaction-butt-comment`, `#reaction-butt-readinglist`) | `aria-label` DIHAPUS pada ketiganya: nama aksesibel dihitung dari teks terlihat (jumlah + label tooltip "Beri nilai" / "Lompat ke Komentar" / "Simpan"), yang menurut definisi memuat teks terlihat. `_reaction_button.html.erb` kini memberi `aria-label` hanya bila ada nilainya (tombol kategori di dalam drawer tidak berubah). | `app/views/articles/_multiple_reactions.html.erb`, `_reaction_button.html.erb` (inti) |
| `heading-order` `/t/<kanal>` | h3 sidebar (Panduan, Tentang, Moderator, Diskusi, Tren) menjadi h2; kelas `crayons-subtitle-3` tetap, tampilan sama. | `app/views/stories/tagged_articles/_sidebar.html.erb`, `_sidebar_additional.html.erb` (inti) |
| `link-in-text-block` (notice kanal, ajakan `/enter`) | `text-decoration: underline` untuk tautan dalam `.crayons-notice`, kalimat persetujuan, ajakan daftar/masuk. Tubuh artikel dan halaman sudah bergaris bawah (`.text-styles a`). | `opini/_a11y.scss` |
| `color-contrast` `/enter` (`.color-secondary` grey-500) | `.registration__actions .color-secondary` memakai `var(--card-color-secondary)` (grey-700 terang, grey-300 gelap), token yang sudah ada; warna brand tidak disentuh. | `opini/_a11y.scss` |
| `meta-description` `/enter` dan `?state=new-user` | `content_for :page_meta` dengan `views.auth.page_title.meta_description` (id/en/fr/pt, memuat nama komunitas dari Settings). | `app/views/devise/registrations/new.html.erb` (inti), `config/locales/views/auth/{id,en,fr,pt}.yml` |
| Fokus terlihat | Cincin `outline: 2px solid var(--focus)` untuk `a/button[class*='opini-']` sebagai cadangan (komponen opini sudah punya `:focus-visible`). Skip link "Lompat ke konten" sudah ada (`_top_bar.html.erb`, `components/skip-link.scss`) dan tidak diubah. | `opini/_a11y.scss` |

### Performa
- Logo header: `width`/`height` dari rasio tersimpan lewat `opini_logo_size_attributes` (`Opini::CardHelper`) + `decoding="async"`; CSS (`.site-logo__img { width: auto; height: calc(...) }`) tetap menentukan ukuran, jadi tampilan tidak berubah. Efektif penuh setelah `logo_aspect_ratio` mengisi rasio di staging. (`app/views/layouts/_logo.html.erb`, inti.)
- Gambar LCP: kartu pertama halaman 1 profil dan kanal resmi `eager` + `fetchpriority="high"` (opsi baru `eager_first:` di `opini_render_cards`, local `eager` di `_card.html.erb`); sampul artikel `fetchpriority="high"` + `decoding="async"`. Hero beranda sudah eager + high sebelumnya (tidak diubah); kartu lain tetap `loading="lazy"`, semua kartu sudah ber-width/height dan `decoding="async"`.
- Avatar besar: `ProfileImageUploader` kini `process resize_to_limit: [1600, 1600]` (tanpa upscale, memakai `ForemNative`, bukan MiniMagick). HANYA unggahan baru. GIF/WebP beranimasi dilewati (`if: :single_frame?`) karena resize hanya menyimpan satu frame (diverifikasi: GIF 15 frame menjadi 1 frame bila diproses). Uploader ini juga dipakai Podcast, Page `social_image`, Organization, Tag; batas 1600 px cukup untuk gambar sosial 1200x630. `ArticleImageUploader` TIDAK diubah (cover PNG 600 KB: lebar maksimum belum diketahui, risiko memengaruhi unggah editor; ditunda). Berkas lama (avatar user 4 1,98 MB, cover PNG) tidak berubah sampai diunggah ulang.
- Tidak diubah: pipeline aset (CSS bawaan render-blocking, unused CSS `crayons`/`minimal`), hanya dicatat di `docs/qa-rilis.md`.

### Berkas inti Forem yang disentuh (komentar "Fork Opini Portal (UX6)")
`app/javascript/Search/SearchForm.jsx` (satu atribut), `app/javascript/packs/followButtons.js` (isi `addAriaLabelToButton`, parameter `followType` tidak dipakai lagi), `app/views/articles/_multiple_reactions.html.erb` dan `_reaction_button.html.erb` (hapus/opsionalkan aria-label), `app/views/stories/tagged_articles/_sidebar.html.erb` dan `_sidebar_additional.html.erb` (h3 menjadi h2), `app/views/devise/registrations/new.html.erb` (meta description), `app/views/layouts/_logo.html.erb` (width/height), `app/uploaders/profile_image_uploader.rb` (batas dimensi). Berkas fork: `_a11y.scss`, `views.scss` (satu `@import`), `opini/_card/_cover/_list/_stories` ERB, `Opini::CardHelper`, `uiux_fixes*`. Dampak merge: perubahan kecil per titik; konflik hanya bila upstream mengubah baris yang sama (jaga: aria-label kosong, h2, fungsi label ikuti memakai `locale`). Build `yarn build` perlu karena JS berubah.

### Urutan deploy
1. Deploy kode ke staging; `yarn build` + precompile aset berjalan di pipeline (JS dan SCSS berubah). Pastikan ENV `APP_PROTOCOL=https://` terpasang.
2. `bin/rails opini:uiux:apply[dry_run]`: periksa baris `https_asset_urls: ...` (jumlah baris per kolom, ID artikel, kunci Settings) dan `logo_aspect_ratio`.
3. `bin/rails opini:uiux:apply`, ulang sekali (harus "tidak ada perubahan"). `opini:uiux:status` melaporkan sisa.
4. Cek: `curl -s https://<domain>/ | grep -c 'http://<domain>'` = 0 pada beranda, kanal, artikel (id 1-5), profil, `/enter`; `og:image` artikel https; `/enter` punya meta description; logo header punya width/height; kanal `/t/<kanal>` urutan heading h1 lalu h2.
5. Ukur ulang Lighthouse dan isi kolom "after" di `docs/qa-rilis.md`.
Rollback: revert commit untuk kode; langkah data tidak punya "undo" otomatis, tetapi hanya skema URL (http menjadi https) sehingga aman. Log per langkah mencetak jumlah/kunci yang berubah.

### Risiko
- Tombol aksi artikel tanpa `aria-label`: nama aksesibel jadi "<jumlah> Beri nilai" (urutan jumlah lalu teks sesuai DOM). Bila pembaca layar dianggap kurang jelas, alternatif adalah `aria-label` yang diawali jumlah (butuh JS). Axe `label-content-name-mismatch` perlu diverifikasi di Lighthouse "after" (tidak ada browser di sesi ini).
- Langkah `https_article_bodies` memakai `save!` model: artikel dengan validasi usang bisa gagal (dilaporkan "GAGAL artikel #id", tidak menghentikan langkah lain). Sidekiq/callback artikel (spam check, indexing) berjalan seperti simpan biasa.
- `Settings::General.where("value LIKE ...")` mengandalkan kolom `value` berisi teks YAML yang memuat URL polos; nilai non-string diabaikan.
- Komentar dan Page (`pages.body_markdown`, `comments`) yang memuat tautan `http://<domain>/` TIDAK diubah (di luar tugas); bila diperlukan, tambah langkah berikutnya.
- File scratch `/tmp/gifcheck_spec.rb`, `/tmp/gifcheck.rb`, `/tmp/out.gif` dari verifikasi GIF belum terhapus (sesi tidak mengizinkan `rm` di luar repo); aman dihapus.

### Ditunda / pertanyaan keputusan
1. Infra gambar: imgproxy (ENV `IMGPROXY_ENDPOINT/KEY/SALT` + service) atau Cloudinary akan memberi ukuran responsif untuk berkas lama dan lebar berbeda per tempat pakai (`Images::Optimizer` kini mengembalikan URL asli). Tidak dikonfigurasi. Perlu keputusan biaya/infra.
2. Mengecilkan avatar/cover yang sudah terunggah (user 4 1,98 MB, cover PNG 600 KB): butuh skrip satu kali (unduh, resize, simpan) atau minta penulis unggah ulang. Perlu persetujuan karena mengubah berkas pengguna.
3. `ArticleImageUploader` batas lebar 1600 px: ditunda sampai ada keputusan soal gambar editor.
4. `display_algolia_branding`: matikan di Settings bila Algolia tidak dipakai (menghilangkan tautan dan penjelasan merek), atau biarkan (kini sudah punya label).
5. Mailer/locale dan `ApplicationMailer` (dari UX5) belum diputuskan.
6. Pengukuran Lighthouse "after", usability test, dan verifikasi visual 360/390/768/1280 (tanpa browser di sesi ini) dilakukan orkestrator memakai `docs/qa-rilis.md`.

### Hasil tes
- `bundle exec rspec spec/requests/opini/ux6_release_spec.rb`: 9 contoh, 0 gagal.
- `bundle exec rspec spec/services/opini/uiux_fixes_spec.rb spec/tasks/opini_uiux_spec.rb`: 68 contoh, 0 gagal (termasuk 16 contoh https/logo baru di service dan 1 contoh rake).
- `bundle exec rspec spec/uploaders`: 80 contoh, 0 gagal (4 baru: batas dimensi, tanpa upscale, GIF beranimasi utuh).
- Regresi: `bundle exec rspec spec/requests/opini spec/services/opini spec/helpers/opini spec/tasks spec/i18n_spec.rb spec/uploaders spec/views/articles`: 944 contoh, 0 gagal. `bundle exec rspec spec/requests/stories spec/requests/stories_show_spec.rb spec/requests/stories_index_spec.rb spec/requests/stories_performance_fix_spec.rb spec/requests/articles_spec.rb spec/requests/tags_spec.rb spec/requests/registrations_spec.rb spec/requests/user spec/views`: 451 contoh, 2 gagal (lama, `user_suggestions_spec.rb`), 1 pending.
- Jest: `npx jest app/javascript/__tests__ app/javascript/Search app/javascript/profilePreviewCards app/javascript/packs`: 32 suite, 205 contoh, 0 gagal (tambahan: 2 contoh `followButtons`, 1 contoh Algolia di `Search.test.jsx`). `yarn test` penuh tidak dijalankan ulang (kegagalan lama ArticleCoverImage/Options/Title diketahui).
- `bundle exec rubocop` berkas Ruby yang diubah/baru: 0 offense. `bundle exec erb_lint` pada 10 ERB: bersih. `yarn build`: lulus. `RAILS_ENV=test bin/rails assets:precompile`: lulus (`_a11y.scss` terkompilasi ke `views-*.css`; `public/assets` dihapus, tidak di-track). ESLint tidak dijalankan.

## Sprint 1A - Beranda dan feed (review UI/UX)

Bug P0 dan bahasa dari review UI/UX staging (Seha, admin login). Tidak ada perubahan data, identitas visual, atribusi Forem, atau AGPL. Tidak ada migrasi dan tidak ada langkah rake baru.

### Perubahan per temuan
1. **"Terbaru" hanya 1 artikel (akar masalah)**: `Articles::Feeds::Latest` bawaan memakai `score > N`; dengan `home_feed_minimum_score` = 0 semua tulisan score 0 tersaring. Di `Opini::Home::Queries.feed_scope` (`app/services/opini/home/queries.rb`) `Latest` kini dipanggil dengan batas bawah bawaannya (-20), lalu ambang admin diterapkan sebagai `score >= N` (0 = tidak menyaring); `index_minimum_score` tetap `>=`. `Articles::Feeds::Latest` tidak diubah. Tab Terpopuler (`Timeframe` minggu) dan Pilihan (`base.featured`) memakai `score > -20` dan tidak terpengaruh. Pengurangan hero di halaman 1 (UX3) tetap, dan hanya bila hasil tidak kosong. Query opini lain (`reactions`, `reading`, `programs`, `base`) memakai `> -20`, bukan ambang admin: tidak diubah.
2. **Footer tersembunyi di beranda**: aturan inti `.stories-index + #footer { display: none }` (`views/footer.scss`) ditimpa dari CSS opini: `body:has(.opini-home) .stories-index + #footer.crayons-footer { display: block }` di `opini/_home.scss` (spesifisitas lebih tinggi, tanpa `!important`). Footer ada setelah `#page-content` sehingga tidak menimpa feed. Aturan atribusi kecil UX2 tetap berlaku.
3. **Tombol Tulis ganda**: tombol di baris kanal (`opini/_channel_bar.html.erb`) dihapus untuk semua pengguna; CSS `__write` dihapus (`__search` mobile tetap). Header dipertahankan sebagai tombol Tulis (catatan reviewer: tombol header hanya untuk pengguna login dan disembunyikan di mobile; pengguna anonim kini hanya punya CTA sidebar beranda, dan pengguna login di mobile punya menu navigasi). Blok CTA `_write_cta` di sidebar beranda dipertahankan sebagai satu-satunya CTA di badan halaman. Kunci locale `views.opini.channel_bar.write` dibiarkan (tidak terpakai, aman untuk `i18n_spec`).
4. **Pengalih tab tanpa muat ulang**: `packs/opiniHome.js` mencegat klik tab (`[data-opini-feed-tabs] a`), fetch HTML, mengganti `[data-opini-feed]`, memperbarui `aria-current`, `history.pushState` (`popstate` memulihkan), menjaga `scrollY` dan fokus di tab, mengumumkan hasil lewat `[data-opini-tabs-status]` (aria-live baru di `_feed_tabs`), dan jatuh ke navigasi normal bila fetch gagal atau respons tak berisi feed. Tanpa JS: HTML sama; `href` tab kini berakhiran `#tulisan` (id pada nav) agar browser tidak loncat ke atas. Tab diberi `data-no-instant`. Klik tab yang sedang aktif tidak melakukan apa-apa. Tidak ada data per pengguna (aman untuk cache edge). Muat lebih banyak tidak berubah (delegasi klik yang sama; tautan baru ikut tersisip lewat `importNode`).
5. **Statistik kartu**: ikon SVG dan teks sr-only ganda diganti teks terlihat "<n> nilai · <m> komentar" (kunci locale yang sudah ada: `opini.reactions.card.ratings` bila flag reaksi menyala, kalau tidak `views.opini.card.reactions`; `views.opini.card.comments`). 0 komentar tetap tampil. Pemisah titik tengah `aria-hidden`.
6. **Topik Tren ganda**: daftar `opini-topics` dihapus dari `_sidebar_channels.html.erb` (tabel kanal tetap); chip di atas dipertahankan. CSS `.opini-topics` dihapus. Kunci locale `views.opini.trending.aria_label` masih dipakai strip atas.
7. **Judul hero terpotong**: clamp 3 baris pada `.opini-card__link` dibatalkan untuk varian `large` (`_card.scss`); judul kartu list/compact tetap boleh dipotong. `overflow-wrap: anywhere` sudah ada sehingga tidak ada overflow horizontal di 360px.
8. **Gambar hero terpotong**: varian `large` memakai `object-position: center top` (tetap `cover`, rasio 16:9, tanpa mengubah warna atau konten). Poster infografik berkas tinggi tetap akan terpotong di bagian bawah; kecocokan gambar dengan tema adalah urusan konten user.

### Berkas inti Forem yang disentuh
Tidak ada. Semua perubahan di berkas opini (`app/services/opini`, `app/views/opini`, `app/assets/stylesheets/opini`, `app/javascript/packs/opiniHome.js`). Override footer dilakukan dari CSS opini tanpa mengubah `views/footer.scss`.

### Keputusan konservatif dan pertanyaan untuk user
- CTA badan halaman: dipertahankan satu (`_write_cta` di sidebar). Apakah blok itu mau disembunyikan bagi penulis yang sudah menulis? (butuh data per pengguna, harus di luar cache.)
- Hapus kunci locale `channel_bar.write` di en/fr/pt/id? Dibiarkan agar `i18n_spec` aman.
- Gambar hero: bila poster tinggi sering dipakai sebagai headline, pertimbangkan rasio hero fleksibel (Sprint 2, tipografi/cover).

### Deploy
Tanpa migrasi, tanpa rake. Perlu `yarn build` (JS) dan precompile aset (SCSS) seperti biasa. Kunci fragment beranda memakai `release_adjusted_cache_key` (lewat `opini_cache_key`), jadi deploy baru otomatis membuang cache lama (termasuk baris kanal 1 jam yang memuat tombol Tulis lama dan kartu dengan ikon). Cache edge Fastly mengikuti TTL halaman.

- Pertanyaan baru (temuan reviewer): pengguna anonim dan pengunjung mobile tidak punya tombol Tulis di halaman artikel/tag/profil sejak tombol baris kanal dihapus. Perlu keputusan: tombol Tulis/Daftar khusus anonim di header, atau biarkan.

### Review kode (reviewer terpisah)
Tanpa Critical. Important yang diperbaiki: `popstate` tidak lagi `reload` atau berlomba dengan InstantClick bila halaman bukan beranda bertab, `replaceState` menggabung state lama, klik tab aktif saat permintaan lain berjalan kini membatalkan permintaan itu. Minor diperbaiki: fallback jalur `popstate` memakai `location.replace`; pengumuman aria-live dikosongkan dulu dan memuat nama tab. Minor tidak dikerjakan: indikator memuat (`aria-busy`), ambang admin di bawah -20 dibatasi -20 oleh `Latest` (perilaku bawaan), pemisah titik tengah bisa jatuh di ujung baris saat membungkus.

### Hasil tes
- `bundle exec rspec spec/requests/opini spec/services/opini spec/helpers/opini spec/tasks spec/i18n_spec.rb spec/requests/tags_spec.rb spec/views`: 937 contoh, 0 gagal, 1 pending (lama).
- `bundle exec rspec spec/requests/stories spec/requests/stories_show_spec.rb spec/requests/stories_index_spec.rb spec/requests/articles_spec.rb`: 200 contoh, 0 gagal.
- Setelah perbaikan rubocop: `bundle exec rspec spec/helpers/opini/card_helper_spec.rb spec/requests/opini/home_spec.rb spec/services/opini/home/queries_spec.rb spec/requests/opini/sprint1a_home_spec.rb`: 113 contoh, 0 gagal. Spec baru: 4 di `queries_spec` (score 0, ambang 5, paginasi, hero 4 dari 8), 7 di `sprint1a_home_spec`, 1 di `card_helper_spec`.
- Jest `npx jest --config jest.config.js app/javascript/packs/__tests__/opiniHome.test.js --coverage=false`: 11 contoh, 0 gagal (7 baru untuk tab). `yarn test` penuh (tahap sebelum perbaikan reviewer): 45 gagal baseline, tidak bertambah.
- `bundle exec rubocop` berkas Ruby diubah/baru: 0 offense. `bundle exec erb_lint` 4 ERB: bersih. `yarn build`: lulus. `RAILS_ENV=test bin/rails assets:precompile`: lulus; CSS terkompilasi memuat aturan footer dan clamp-unset (`public/assets` dan `.sass-cache` dihapus). ESLint dan prettier tidak bisa dijalankan di sesi ini (perlu persetujuan); format dijaga manual.

## Sprint 1B - Bahasa, alt gambar, a11y sisa

Lanjutan review UI/UX staging. Tidak ada perubahan data, identitas visual, atribusi Forem, atau AGPL. Tanpa migrasi dan tanpa langkah rake baru (isi artikel di database tidak diubah; alt diisi saat render).

### Perubahan per butir
1. **Bahasa (teks hardcode Inggris jadi locale)**: kunci baru di bagian `core` pada `config/locales/{en,id,fr,pt}.yml` (sekitar 75 kunci, semua ikut payload JS karena seluruh `core` dikirim lewat `i18n_translations_for_javascript`; tidak perlu mengubah `i18n_helper.rb`). Dipakai oleh: menu "Report Abuse" profil dan organisasi (`core.report_abuse` yang sudah ada), pencarian (`SearchForm.jsx` aria-label "Search term" dan "Search"; `articles_search/index.html.erb` aria-label tombol; pesan "No results match that query" di `searchParams.js`), langganan komentar (`CommentSubscription.jsx`, `subscribeButton.js`; label disusun dari kata kerja + target agar urutan kata bisa berbeda per bahasa), Daftar Bacaan (`readingList.jsx`, `TagList.jsx`; nilai opsi "all tags" tetap karena dicocokkan regex di `searchableItemList.selectTag`), komentar (`commentsPage.js`: form balasan, tombol Balas/Suka, menu Ubah/Hapus/Pengaturan, pemberitahuan balasan terkirim; `commentDropdowns.js`; `CommentListItem.jsx` "See more"), kartu feed React (`CommentsCount`, `ReactionsCount`, `Video`, `LoadingArticle`, `FavoritedMarker`, `Meta` pengungkapan AI, `Article.jsx` aria-label Moderasi), blokir pengguna (`blockButton.js`: label, konfirmasi, pesan galat), widget pengikut sidebar (`sidebarUser.jsx`, `SidebarWidget.jsx`), `comments/settings.html.erb` tombol "Unsubscribe from parent post" (kunci baru `views.comments.settings.subscribe.unsubscribe_parent`, en/fr/id).
   - **"Flag to Admins"**: ternyata teks CSS `::after` di `views/mod-actions.scss` (bukan JS atau ERB). Teks dipindah ke `moderations/actions_panel.html.erb` memakai `views.moderations.actions.flag_to_admins` (id: "Laporkan ke Admin"); aturan `content:` dihapus dari SCSS.
   - **"Add Comment" pada hasil pencarian komentar**: tidak ada literal "Add Comment" di kode (hanya `core.add_comment`, id "Tambah komentar", dipakai `CommentsCount.jsx`). Kemungkinan terlihat saat payload terjemahan tidak termuat; tidak ada perubahan khusus. Perlu dicek ulang di staging setelah deploy.
   - **Belum diterjemahkan (sengaja)**: editor artikel (`article-form/*`: judul, cover, opsi, seri, toolbar; baseline Jest rusak untuk Title/Options/ArticleCoverImage sehingga menyentuhnya berisiko), dasbor analitik, listing, onboarding, template respons, `flagButton.js`/`spamButton.js` (alat moderator), mailer `trusted_role_email` (html+text, tidak trivial), `agent_sessions/_curator` (admin). Ini kandidat Sprint 2.
2. **Alt gambar**: kartu list/large (`opini/articles/_card.html.erb`) dan gambar pick hero (`opini/home/_hero_pick.html.erb`) kini beralt judul artikel (di-escape ERB). Cover halaman baca sudah beralt "Gambar sampul untuk <judul>" (`views.opini.article.cover_alt`), tidak diubah. Gambar di body artikel: helper baru `Opini::ReadingHelper#opini_fill_image_alts(html, title)` mengisi alt kosong/hilang dengan teks `figcaption` pada `<figure>` induk (maks 125 karakter), selain itu judul artikel; alt yang sudah ada tidak ditimpa. Biaya: tanpa `<img` atau tanpa gambar beralt kosong, string asli dikembalikan tanpa parsing; selain itu satu parse `Nokogiri::HTML.fragment` (pola yang sama dengan `Html::Parser`). Hasil tetap memakai `html_safe` di view seperti semula (HTML masuk sudah disanitasi Forem; nilai alt di-escape serializer). Hanya aktif bila flag `:opini_article` menyala.
   - **Keputusan avatar**: avatar penulis di kartu, profil, kotak penulis, dan sidebar tetap `alt=""` (dekoratif; nama penulis ada tepat di sebelahnya, mengganda hanya membuat pembaca layar membaca nama dua kali).
3. **A11y sisa**: (a) `layouts/_top_bar.html.erb`: tautan Algolia hanya dirender bila `display_algolia_branding` aktif dan diberi `aria-label` (`views.search.powered_by`); tautan kosong tidak ada lagi. (b) `img.registration__logo` di `devise/registrations/_registration_form`, `devise/passwords/new`, `magic_links/new`: `width`/`height` dari `opini_logo_size_attributes` (rasio logo, pola UX6) dan `decoding="async"`; CSS (`height: 48px; width: auto`) tetap menentukan tampilan, atribut hanya mencadangkan ruang.
4. **Panel moderasi di iframe**: dikerjakan (kecil, 5 baris). Penyebab: layout merender top bar, baris kanal opini, dan side bar di dalam iframe karena `embedded_view?` hanya benar bila `?mode=embed`; CSS `hidden-shell` hanya menyembunyikan `.crayons-header`/footer/side-nav dan tidak menyembunyikan baris kanal opini. `ModerationsController#embedded_view?` kini juga benar untuk aksi `actions_panel` sehingga layout tidak merender nav sama sekali dan body ber-kelas `hidden-shell` dari server (tanpa kedipan). Aksi `actions_panel` memakai `no_store`, jadi tidak ada risiko cache edge. Tidak ada perubahan JS.

### Berkas inti Forem yang disentuh (semua bertanda "Fork Opini Portal (Sprint 1B)")
- Controller: `app/controllers/moderations_controller.rb` (override `embedded_view?`). Dampak merge: kecil; konflik hanya bila upstream mengubah blok `private` awal.
- View: `articles/show.html.erb` (1 baris memanggil helper alt), `comments/settings.html.erb`, `stories/articles_search/index.html.erb`, `layouts/_top_bar.html.erb`, `moderations/actions_panel.html.erb`, `devise/registrations/_registration_form.html.erb`, `devise/passwords/new.html.erb`, `magic_links/new.html.erb`. Dampak merge: baris tunggal, mudah diselesaikan ulang.
- SCSS: `assets/stylesheets/views/mod-actions.scss` (hapus `content: 'Flag to Admins'`).
- JS: `Search/SearchForm.jsx`, `CommentSubscription/CommentSubscription.jsx`, `readingList/readingList.jsx`, `readingList/components/TagList.jsx`, `profileDropdown/blockButton.js`, `sidebar-widget/*`, `articles/Article.jsx`, `articles/LoadingArticle.jsx`, `articles/components/{CommentListItem,CommentsCount,FavoritedMarker,Meta,ReactionsCount,Video}.jsx`, `packs/{commentsPage,commentDropdowns,organizationDropdown,profileDropdown,searchParams,subscribeButton}.js`. Dampak merge: sedang (banyak berkas, perubahan kecil dan seragam: `locale('core....')`). Bila upstream menambah teks baru, tambahkan kunci di empat locale.
- Locale: `config/locales/{en,id,fr,pt}.yml` bagian `core` (kunci ditambah setelah `search_submit_search`), `config/locales/views/comments/{en,fr,id}.yml`.
- Tes inti yang disesuaikan: `CommentSubscription.test.jsx`, `subscribeButton.test.js`, `FavoritedMarker.test.jsx`, `ArticleLoading.test.jsx`, `ArticleModerationButton.test.jsx` (memuat `i18nSupport` karena teks kini dari locale), `Article.test.jsx` (memuat en.yml ke memori modul lalu menghapus div payload agar snapshot tidak membengkak; snapshot diperbarui: aria-label Moderasi dan "Add comment" kini terisi), `spec/requests/opini/home_spec.rb` (alt hero = judul).

### Keputusan, risiko, pertanyaan
- Nilai `fr` dan `pt` pada kunci `core` baru diterjemahkan sederhana; kunci `views.comments.settings.subscribe.unsubscribe_parent` di `fr` masih berbahasa Inggris (mengikuti isi `fr` sekitarnya yang memang salinan Inggris); `pt` untuk kunci itu tidak ada (struktur `pt` komentar berbeda, `i18n_spec` lulus).
- Alt kartu = judul membuat pembaca layar membaca judul dua kali (gambar lalu tautan). Itu permintaan user; bila terasa mengganggu, kembalikan `alt=""` untuk kartu dan tetap isi alt di hero.
- Alt body memakai judul artikel untuk semua gambar tanpa caption (tanpa penomoran). Penulis tetap disarankan mengisi alt sendiri.
- Skrip pembantu sempat ditaruh di `tmp/` (di-gitignore) lalu dihapus.
- Perlu verifikasi di staging setelah deploy: `/seha` menu "Laporkan penyalahgunaan", `/search?q=ai`, Daftar Bacaan, tombol Berlangganan di artikel (login), panel moderasi (tanpa header di iframe), "Add Comment" pada hasil komentar.

### Deploy
Tanpa migrasi dan rake. Perlu `yarn build` (JS) dan precompile aset (SCSS `mod-actions`). Kunci cache fragment beranda memakai `release_adjusted_cache_key`, jadi alt kartu baru otomatis ikut deploy.

### Hasil tes
- `bundle exec rspec spec/helpers/opini/reading_helper_spec.rb spec/requests/opini/sprint1b_spec.rb`: 28 contoh, 0 gagal (13 helper alt, 15 request: kartu/hero/cover, body, panel moderasi, Algolia, logo masuk, aria-label pencarian, kunci locale di empat bahasa dan payload JS).
- `bundle exec rspec spec/requests/opini spec/services/opini spec/helpers/opini spec/tasks spec/i18n_spec.rb`: 893 contoh, 1 gagal (ekspektasi `alt=""` hero di `home_spec.rb:187`, diperbarui sengaja); `home_spec.rb` ulang: 50 contoh, 0 gagal.
- `bundle exec rspec spec/requests/stories spec/requests/stories_show_spec.rb spec/requests/stories_index_spec.rb spec/requests/articles_spec.rb spec/requests/tags_spec.rb spec/requests/search_spec.rb spec/requests/moderations_spec.rb spec/requests/comments_spec.rb spec/requests/registrations_spec.rb spec/views`: 429 contoh, 0 gagal, 1 pending (lama).
- `bundle exec rspec spec/requests/magic_links_spec.rb spec/requests/passwords_spec.rb spec/requests/notification_subscriptions_spec.rb spec/requests/comments_spec.rb`: 107 contoh, 0 gagal.
- Jest penuh `yarn test --coverage=false`: 45 gagal di 7 suite (baseline persis sama: Title, Options, ArticleCoverImage, Onboarding, ProfileForm, generate-css-utility-classes-docs, dan 3 contoh lama di `Article.test.jsx`: video x2 dan user article); 1703 lulus. Jest terkait (`packs`, `Search`, `CommentSubscription`, `articles/components`): 28 suite, 163 contoh, 0 gagal.
- `bundle exec rubocop` berkas Ruby baru/diubah: 0 offense. `bundle exec erb_lint`: berkas baru/diubah bersih kecuali offense lama di baris yang tidak disentuh (`_top_bar.html.erb` baris 4, 6, 17, 70, 71; `magic_links/new.html.erb` baris 64, 77). `yarn build`: lulus. `RAILS_ENV=test bin/rails assets:precompile`: lulus (`public/assets` dan `.sass-cache` dihapus). ESLint tidak dijalankan.

## Sprint 2A - Halaman baca (urutan, tipografi, sidebar)

Tanggal: 10 Des 2026. Belum di-commit/deploy (orkestrator). Keputusan user: `docs/rencana-uiux.md` bagian 9b butir 2, 3, 9, 10, 1.

### Yang diubah
1. **Urutan header** (flag `:opini_article` saja; flag mati = urutan bawaan persis). Cover (`opini/articles/_cover`) kini dirender DI DALAM `.crayons-article__header__meta`, di akhir DOM header, dan diurutkan lewat CSS `order: 3` (breadcrumb -1, kicker 0, h1 dan dek 1, byline 2, cover 3, tag/bagikan 5). Jadi tampilan: breadcrumb, kicker, judul, dek, byline (avatar, nama, lencana, tanggal, Diperbarui, ikuti), cover, lalu isi. Cover tetap beralt judul, `fetchpriority="high"`, `width=1000`/`height` dan `aspect-ratio` (tanpa CLS). Catatan: DOM-order byline masih sebelum h1 (pola bawaan Forem sejak F3, urutan visual lewat CSS); tidak diubah. Video (YouTube/Mux/Twitch/player) tetap di atas seperti semula; cover tidak dirender bila ada video.
2. **Tipografi**: `app/assets/stylesheets/opini/_typography.scss` (baru, diimpor di `views.scss`): `@font-face` Source Serif 4 variabel (latin normal, latin-ext normal, latin italic; `font-display: swap`; bobot `200 900`; `unicode-range`) + `Source Serif 4 Fallback` (`local(Georgia)`, `size-adjust: 96%`, override ascent/descent; nilai PENDEKATAN, belum diukur di browser). Variabel `--opini-content-font`: Source Serif 4 bila body `serif-article-body`, `sans-serif-article-body`, atau tanpa kelas `*-article-body`; selain itu (comic/mono/dyslexic) mengikuti `--content-font-family` bawaan. Dipakai hanya untuk `#article-body` (h2/h3/h4/blockquote `font-family: inherit`), h1 judul, dek. Isi: `font-size: 1.125rem` (18px pada ukuran dasar; rem agar mengikuti pengaturan pembaca), `line-height: 1.7`, lebar baca `45rem` tetap. UI (header, tombol, kartu, komentar) tidak berubah. Manifest `link_tree ../fonts` sudah mencakup `fonts/opini/**` (tidak perlu diubah). Preload: `opini/articles/_meta.html.erb` (hanya halaman baca opini; `font_path` digest, same-origin, `crossorigin`). CSP: `font_src :self, :https, :data` sudah meloloskan font same-origin.
3. **Sidebar kanan dihapus** pada `opini_article`: satu kondisi `unless opini_article` membungkus `<aside class="crayons-layout__sidebar-right">` (kartu penulis, "Lebih banyak dari", billboard sidebar). Layout diberi kelas `crayons-layout--opini-article` (CSS: kolom `rel kiri 4rem | isi minmax(0,1fr) | kolom kosong 4rem` di layar >= l agar kolom baca benar-benar di tengah). Kartu penulis kini dua kali saja: byline + "Tentang penulis" (`opini-author`, satu-satunya). Author box sudah memuat avatar, nama, lencana, bio/fallback (+ajakan pemilik UX-07), tombol ikuti, tautan profil dan daftar "Tulisan lain dari <nama>" (kartu ringkas, sampai batas `Opini::Reading.author_ids`). Teks tautan profil diubah menjadi "Lihat profil dan semua tulisan penulis" (4 locale). Tulisan Terkait tetap di footer.
4. **Mobile**: padding bawah `.article-wrapper:has(> .opini-article)` (4,5rem + safe-area) untuk bilah aksi fixed sudah ada dan dipertahankan; cover memakai `width:100%`, judul `overflow-wrap:anywhere`. Tanpa browser, 360px belum diuji visual (hanya diperiksa lewat CSS).
5. **Tombol Tulis sekunder**: kelas `opini-write-cta` pada dua tombol Tulis di `layouts/_top_bar.html.erb` (cabang subforem root berupa `<button>` tanpa href, jadi selector atribut tidak cukup). CSS di `opini/_a11y.scss`: transparan, batas `--base-60`, teks warna isi, ukuran kecil. Tombol Daftar (anonim) tetap branded. Bila `accent_background_color_hex` diset, aturan `!important` bawaan (teks/batas putih) tetap menang, sesuai latar header berwarna.

### Bukti ukuran font (berkas di repo)
- latin normal 50.936 B (~49,7 KB; selalu dimuat, dipreload), latin-ext normal 42.212 B (hanya bila ada aksara latin-ext), latin italic 51.576 B (hanya bila ada teks miring). Halaman tipikal (tanpa latin-ext, dengan miring): ~100 KB; tanpa miring: ~50 KB. Target <= 55 KB tercapai untuk halaman tanpa teks miring; halaman dengan miring/blockquote menambah ~50 KB (sesuai catatan "italic sesuai kebutuhan"). `RAILS_ENV=test bin/rails assets:precompile` menghasilkan URL ber-digest di CSS (`/assets/opini/source-serif-4/source-serif-4-latin-wght-normal-<digest>.woff2`), tiga `@font-face` + fallback terverifikasi di `views-*.css`.

### Berkas inti Forem yang disentuh
- `app/views/articles/show.html.erb` ("Fork Opini Portal (Sprint 2A)"): (a) kelas layout bersyarat, (b) cabang cover bawaan menjadi `!opini_article && main_image`, (c) render cover opini di akhir header meta, (d) `unless opini_article` di sekitar aside kanan. Dampak merge: 4 titik kecil; konflik bila upstream mengubah blok cover/aside.
- `app/views/layouts/_top_bar.html.erb`: tambah kelas `opini-write-cta` di dua tombol Tulis. Dampak: dua string kelas.
- Berkas fork: `opini/articles/_meta.html.erb` (preload), `opini/_article.scss`, `opini/_a11y.scss`, `opini/_typography.scss` (baru), `views.scss` (satu import), locale `views/opini/{id,en,fr,pt}.yml`.

### Keputusan
- Tidak membuat langkah `Opini::UiuxFixes` (tidak ada perubahan data).
- Preload hanya via `page_meta` halaman baca opini (tidak lewat layout). Pada navigasi InstantClick `<head>` tidak diganti, jadi font dimuat lewat CSS saat dibutuhkan (tanpa preload; wajar).
- Billboard `post_sidebar` pada artikel opini tidak lagi dirender (ikut aside).

### Risiko / pertanyaan
- Nilai `size-adjust`/override fallback perlu dicek dengan Lighthouse CLS di staging.
- Italic 50 KB akan terunduh di hampir setiap artikel yang memakai blockquote (gaya miring); bila ingin hemat, hapus `font-style: italic` blockquote opini atau terima biaya itu.
- Tidak ada verifikasi visual browser (tidak tersedia).

### Hasil tes
- `bundle exec rspec spec/requests/opini/sprint2a_reading_spec.rb`: 11 contoh, 0 gagal (urutan header, satu cover/beralt, sidebar hilang, satu author box, preload font tanpa Google Fonts, flag mati = tata letak bawaan, sumber SCSS).
- `bundle exec rspec spec/requests/opini spec/helpers/opini spec/services/opini spec/i18n_spec.rb spec/tasks/opini_uiux_spec.rb spec/requests/articles_spec.rb spec/requests/stories_show_spec.rb`: 890 contoh, 0 gagal (sebelum penambahan 1 contoh spec baru; `spec/requests/opini` + `articles_spec` sesudahnya: 428 contoh, 0 gagal). `spec/views spec/requests/stories`: 163 contoh, 0 gagal, 1 pending (lama).
- `bundle exec rubocop` spec baru: bersih. `erb_lint`: `show.html.erb` dan `_meta.html.erb` bersih; `_top_bar.html.erb` hanya offense lama (baris 4, 6, 16, 17). `RAILS_ENV=test bin/rails assets:precompile` lulus (public/assets dan .sass-cache dihapus). `yarn build` tidak dijalankan (tidak ada JS yang disentuh).

### Sprint 2A: hasil review terpisah
- Tidak ada temuan Critical. Important (kolom tengah bergantung urutan impor CSS) diperbaiki: selector `.crayons-layout.crayons-layout--opini-article`; `.article-wrapper { max-width }` yang tidak perlu dihapus.
- Diterima/dicatat: tanpa `.crayons-layout__sidebar-right`, `billboardInteractivity.jsx` dan `shared/_billboard.html.erb` jatuh ke cabang `document.body.appendChild` (billboard minimized muncul di akhir body atau tidak ada; tidak error). Preload font berlaku juga bagi pembaca yang memilih font comic/mono (sedikit boros). `local('Georgia')` tidak ada di Android/Linux, jadi fallback ber-size-adjust hanya membantu sebagian platform. Heading isi mengikuti font pilihan pembaca (satu font).

## Sprint 2B - Kategori nilai

Keputusan user: jantung diganti kategori nilai ala Kompasiana (Aktual, Inspiratif, Bermanfaat, Menarik, Unik). Tanpa slug baru dan tanpa migrasi; semua di balik flag `:opini_reactions` (flag mati = tampilan bawaan Forem persis).

### Pemetaan akhir (slug tetap, hanya label/ikon/urutan)
| Urutan | Slug | id | en | Ikon di drawer |
| --- | --- | --- | --- | --- |
| 1 | fire | Aktual | Timely | `fire.svg` (bawaan) |
| 2 | unicorn | Inspiratif | Inspiring | `multi-unicorn.svg` (bawaan) |
| 3 | like | Bermanfaat | Useful | `opini/reaction-bermanfaat.svg` (baru, bohlam; menggantikan sparkle-heart) |
| 4 | raised_hands | Menarik | Interesting | `raised-hands.svg` (bawaan) |
| 5 | exploding_head | Unik | Unique | `exploding-head.svg` (bawaan) |

- fr/pt diisi sederhana (D'actualité/Atual, Intéressant/Interessante, Unique/Único, dst).
- Label lama Mencerahkan, Setuju, Tajam hilang. Data reaksi lama tidak berubah: reaksi `exploding_head` yang dulu "Mencerahkan" kini tampil "Unik", `raised_hands` "Setuju" menjadi "Menarik", `fire` "Tajam" menjadi "Aktual". Makna agak bergeser untuk reaksi lama (staging hanya data uji).
- Tombol utama "Beri nilai": ikon `sparkles.svg` (bawaan crayons, mengikuti warna teks) dan varian aktif `opini/sparkles-active.svg` (baru, kuning, `image_tag`). Bukan jantung. Teks tetap menyertai ikon (tooltip "Beri nilai", aria-label tiap kategori).
- Urutan lewat `ReactionCategory#position` (override saat flag nyala, `Opini::Reactions::DISPLAY_POSITIONS`); `config/reactions.yml` tidak diubah. Ikon lewat `ReactionCategory#icon` (`Opini::Reactions::ICON_OVERRIDES`). Satu titik, otomatis berlaku di drawer, rincian per kategori (`_multiple_engagements`), `reaction-category-resources` (ikon ringkasan kartu JS), notifikasi, dan serializer feed.
- Notifikasi (flag nyala): "X memberi nilai pada <judul> [ikon] **Label**" (kunci `opini.reactions.notification.verb_html`, 4 locale); label kini terlihat, bukan hanya tooltip.
- Cache: `CACHE_VERSION` menjadi `opini-reactions-v2`, `cache_token` menjadi `r2-<locale>` sehingga fragmen beranda lama terbuang saat deploy. Setelah deploy: `bin/rails opini:reactions:enable` (purge beranda), tanpa migrasi.

### Berkas inti Forem yang disentuh (semua bergerbang flag, berkomentar "Sprint 2B")
- `app/models/reaction_category.rb`: `position` dan `icon` kini method dengan override (attr_reader dikurangi). Dampak merge kecil.
- `app/views/articles/_multiple_reactions.html.erb`: ikon tombol utama bersyarat flag.
- `app/views/notifications/_single_reaction.html.erb`, `_aggregated_reactions.html.erb`: kunci verb dan label terlihat bersyarat flag.

### Yang sengaja tidak diubah / sisa
- Reaksi komentar tetap jantung bawaan ("Suka", `views.comments.footer.heart.*`): mengubahnya menyentuh helper komentar dan JS; dipertahankan.
- Teks JS kartu lama (`core.reaction` "Reaksi", `ReactionsCount.jsx`) dan `views.reactions.summary` masih "reaksi" di halaman non-opini (tag/profil memakai kartu JS legacy). JS menambah "s" pada kata, jadi mengganti kata di locale perlu perubahan JS; belum dikerjakan.
- Bilah sticky mobile memakai partial yang sama (`_multiple_reactions`), jadi otomatis ikut.
- Tidak ada SCSS/JS disentuh: `yarn build` dan `assets:precompile` tidak diperlukan.

### Tes
- `spec/services/opini spec/requests/opini spec/helpers/opini spec/i18n_spec.rb spec/tasks/opini_reactions_spec.rb`: 858 contoh, 0 gagal.
- `spec/requests/reactions_spec.rb spec/requests/notifications_spec.rb spec/models/reaction_spec.rb spec/models/reaction_category_spec.rb spec/views spec/requests/articles_spec.rb spec/requests/stories_show_spec.rb`: 234 contoh, 0 gagal, 1 pending lama.
- rubocop (4 berkas) dan erb_lint (3 ERB) bersih.

### Sprint 2B: hasil review terpisah
- Tidak ada Critical. Important diperbaiki: spec notifikasi agregat (2 aktor, 2 kategori) plus escape judul berisi `<script>`; ikon `alt=""` pada notifikasi saat flag nyala (label sudah terlihat). Minor diperbaiki: `app/views/shared/_stats.html.erb` memakai `image_path` (ikon `opini/*` ber-digest; berkas inti, dampak merge kecil, berkomentar Sprint 2B).
- Dicatat: `Opini::Reactions.refresh_caches!` hanya mem-purge beranda. Halaman artikel (drawer dan resource kategori) mengikuti TTL edge, jadi setelah flag diubah/deploy, artikel yang di-cache Fastly bisa menampilkan label lama sampai TTL habis; bila perlu purge manual artikel di Fastly. Kontras warna ikon bohlam/kilau aktif agak terang (tidak memblokir, label selalu menyertai).
- Tes ulang: `spec/requests/opini/reactions_spec.rb spec/requests/notifications_spec.rb spec/views`: 108 contoh, 0 gagal, 1 pending lama.

## Sprint 2C - Kartu konsisten dan saran sumber Fakta

### Kartu dan editor

- Partial baru `app/views/opini/articles/_card_meta.html.erb` merender jenis tulisan pada baris pertama metadata setelah judul dan cuplikan, bila ada. Berikutnya nama penulis, ikon Lencana Penulis Terpercaya, kanal, dan tanggal dari `opini_card_time`. Angka `N nilai · M komentar` selalu berada setelah byline pada kartu editorial, termasuk saat flag kategori nilai mati.
- `_card.html.erb` dan `_hero_pick.html.erb` memakai partial itu. Feed, Terpopuler, Nilai Tertinggi, Diangkat Kembali, Topik Pilihan, kanal resmi, profil, dan rekomendasi artikel memakai kedua jalur tersebut. Pencarian saat ini memakai kartu Forem bawaan. Estimasi waktu baca tetap tersedia di halaman artikel.
- Pemicu “Apa ini?” membuka penjelasan dari locale id/en/fr/pt lewat `details/summary` dan menautkan ke `/kriteria-kurasi`. `title` memuat penjelasan, dan `aria-describedby` menunjuk ID unik per kartu. Tema memakai token dan tipografi yang sudah ada. Perubahan SCSS ada pada `opini/_{badges,card,home,kinds}.scss`.
- `ArticleKinds.jsx` memberi saran saat jenis Fakta dan tidak ada baris tautan HTTP(S). Rujukan tertulis tetap diterima. Kotak centang “Belum terverifikasi” dihapus karena penanda diterapkan oleh server. `Opini::ArticleMeta` menerima Fakta tanpa sumber saat terbit maupun saat diajukan ke F7 dan otomatis memberi penanda “Belum terverifikasi”. Draf biasa tetap dapat ditambah sumber dengan pembaruan sumber saja. Batas panjang dan jumlah baris sumber tetap berlaku. API yang menambah sumber ke Fakta yang sudah berstatus belum terverifikasi mengirim `opini_unverified: false` bersama sumber.

### Berkas inti dan deploy

- `app/controllers/stories/tagged_articles_controller.rb` memilih dua kolom metadata tambahan hanya untuk kanal resmi saat flag jenis tulisan aktif. Surrogate key jenis tulisan dan lencana ikut pada respons kanal editorial, termasuk saat kedua flag itu mati. Risiko merge ada di blok seleksi kolom dan cache header daftar artikel. Kanal lama yang sudah masuk cache sebelum rilis dapat menunggu TTL edge hingga 24 jam atau dipurge oleh orkestrator.
- `spec/requests/api/v1/docs/articles_spec.rb` dan `swagger/v1/api_v1.json` mendokumentasikan kontrak sumber opsional. Tidak ada rute atau parameter API baru. RSwag gagal dimuat karena koneksi PostgreSQL lokal ditolak sandbox. JSON diperbarui sesuai deskripsi spec dan lulus parsing.
- Setelah orkestrator men-deploy kode dan aset, dengan flag jenis tulisan aktif, jalankan `bin/rails opini:uiux:apply[dry_run]`, tinjau keluaran, jalankan `bin/rails opini:uiux:apply`, lalu cek `bin/rails opini:uiux:status`. Langkah `explain_article_kinds` menambah penjelasan empat jenis pada Page Kriteria Kurasi. Pada instalasi baru, jalankan task setelah mengaktifkan flag untuk membuat Page yang belum tersedia. Langkah melewati Page non-tingkat-atas, berformat khusus, atau dengan heading yang sudah ada. Tidak ada migrasi maupun pengubahan isi artikel.
- Review terpisah menangkap akses bantuan melalui keyboard dan sentuhan, purge label kanal saat flag berubah, serta kompatibilitas draf tanpa sumber. Ketiganya ditangani. Pemeriksaan browser dan request spec masih diperlukan di lingkungan dengan database uji yang dapat diakses.

### Verifikasi

- `bundle exec rspec spec/i18n_spec.rb` lulus dengan 4 contoh dan 0 gagal. Perintah regresi `bundle exec rspec spec/requests/opini spec/services/opini spec/helpers/opini spec/views spec/i18n_spec.rb spec/requests/stories* spec/models/article_spec.rb spec/models/opini/article_meta_spec.rb spec/validators spec/tasks/opini* spec/requests/articles_spec.rb` berhenti pada pemuatan dengan 0 contoh, 0 kegagalan contoh, dan 97 galat koneksi PostgreSQL di luar contoh. Smoke test Rails tanpa database lulus pada 4 varian HTML dan 4 keadaan validasi.
- RuboCop lulus pada 11 berkas dan `bundle exec erb_lint app/views/opini/articles/_card.html.erb app/views/opini/articles/_card_meta.html.erb app/views/opini/home/_hero_pick.html.erb` lulus pada 3 ERB. ESLint terhenti saat memuat konfigurasi `eslint-config-preact` karena properti `__esModule`.
- `yarn test --runInBand --coverage=false --runTestsByPath app/javascript/article-form/opini/__tests__/ArticleKinds.test.jsx app/javascript/article-form/opini/__tests__/ReviewBanner.test.jsx app/javascript/article-form/opini/__tests__/validation.test.js` lulus dengan 27 tes dan 0 gagal. Uji saran sumber terbukti gagal saat dijalankan dengan komponen sebelum perubahan.
- `yarn test --runInBand` menghasilkan 1.704 tes lulus dan 45 gagal pada tujuh suite baseline (`Article`, `ArticleCoverImage`, `Onboarding`, `Options`, `ProfileForm`, `Title`, dan `generate-css-utility-classes-docs`).
- `yarn build` dan `RAILS_ENV=test bin/rails assets:precompile` lulus. Keluaran `public/assets` dan `.sass-cache` yang tidak dilacak dibersihkan.

## Sprint 2D - Kanal, ambang widget, CTA

### Perubahan dan keputusan

- Navigasi global menampilkan Beranda, enam kanal utama, dan tombol Lainnya untuk tiga kanal sisanya. Baris utama tetap dapat digeser horizontal. Panel berada di luar area gulir agar tautan dapat dibuka di layar sempit. Tombol memiliki `aria-expanded`, mendukung Tab dan Escape, mengembalikan fokus saat Escape, serta menandai kanal aktif termasuk saat berpindah via InstantClick. Kanal kosong tetap dapat dibuka. Footer tetap memuat sembilan kanal.
- Empat widget peringkat baru boleh tampil ketika jumlah `Article.published.from_subforem` mencapai ambang. Jumlah tulisan terbit disimpan selama 90 detik per subforem melalui `Opini::Home.cache_key`. Kunci fragmen sidebar mencakup status ambang. Kegiatan dapat tampil sendiri. Saat tak ada widget, elemen sidebar dihilangkan dan feed memakai satu kolom selebar badan beranda. Tab Terpopuler tetap tersedia.
- Kanal & Topik Aktif menjadi daftar tautan sesuai urutan aktivitas dengan kanal tanpa aktivitas dilewati. Kolom 7 dan 30 hari serta jumlah tulisan pada Penulis Aktif dihapus. Posisi peringkat dan metrik nilai/komentar per kartu dari Sprint 2C tetap dipakai.
- Blok ajakan menulis dan ajakan dari banner Topik Pilihan di badan beranda dihapus. Tautan baca Topik Pilihan, ajakan di editor, dan CTA kanal kosong tetap tersedia. Instruksi Page bantuan Program Topik mengarahkan penulis ke tombol Tulis di header untuk menambah tag topik.

### Berkas dan dampak merge

- Baru: `app/models/settings/opini.rb`, `app/services/opini/config.rb`, `lib/tasks/opini_config.rake`, `spec/requests/opini/sprint2d_home_spec.rb`, `spec/services/opini/config_spec.rb`, `spec/tasks/opini_config_spec.rb`, dan `app/javascript/packs/__tests__/opiniChannelBar.test.js`.
- Berkas fork yang diubah: `app/views/opini/_channel_bar.html.erb`, `home/{index,_sidebar,_sidebar_authors,_sidebar_channels,_topic}.html.erb` (dalam `app/views/opini`), `app/javascript/packs/opiniChannelBar.js`, `app/assets/stylesheets/opini/_{home,channels,programs}.scss`, `app/helpers/opini/home_helper.rb`, `app/services/opini/home/queries.rb`, `page_content.rb` dan `uiux_fixes.rb` (dalam `app/services/opini`), beserta locale id/en/fr/pt dan spec regresi. Partial `_write_cta.html.erb` dihapus.
- Perubahan produksi terbatas pada berkas fork. Integrasi memakai tabel dan DSL Settings yang ada, serta surrogate key respons yang diberi tag dari partial navigasi. Aset JS perlu dibangun ulang dan SCSS diprecompile.

### Konfigurasi dan urutan deploy

- `primary_channels` berupa tepat enam slug kanal resmi yang berbeda, diurutkan sesuai masukan. Bawaan: `opini nasional ekonomi teknologi humaniora budaya`. Lainnya berisi sisa kanal menurut urutan resmi.
- `ranking_widgets_min_articles` menerima bilangan bulat nol atau lebih. Bawaan: `30`. Nol mengizinkan peringkat segera ketika widget memiliki konten. Keduanya tersimpan di `site_configs`. Pengaturan bisa diubah tanpa deploy melalui rake. UI admin dapat dipertimbangkan jika operator perlu sering mengganti susunan.
- Setelah orkestrator men-deploy kode dan aset, lihat konfigurasi dengan `bin/rails opini:config:status`. Jika diperlukan, contoh perubahan: `bin/rails 'opini:config:set[primary_channels,opini nasional ekonomi teknologi humaniora hiburan]'` atau `bin/rails 'opini:config:set[ranking_widgets_min_articles,40]'`. Slug juga dapat dipisah dengan koma. Menjalankan ulang nilai yang sama melaporkan "tidak ada perubahan" dan meminta purge ulang di lingkungan deploy. Penulisan lewat rake diserialkan dengan advisory lock PostgreSQL.
- Jalankan `bin/rails 'opini:uiux:apply[dry_run]'`, tinjau semua langkah yang muncul, lalu `bin/rails opini:uiux:apply` dan `bin/rails opini:uiux:status`. Langkah `update_program_topic_instructions` hanya mengganti butir lama yang persis cocok di bawah heading "Cara Ikut Topik Pilihan" pada Page tingkat atas `program-topik`; format khusus dan pengalihan dilewati. Jalankan kedua kali untuk memastikan "tidak ada perubahan". Tidak ada migrasi. Belum ada aksi terhadap staging atau produksi.
- Token konfigurasi memisahkan fragmen kanal dan sidebar. Fastly dapat membersihkan respons yang sudah membawa surrogate key `opini-channel-bar`. Respons lama sebelum rilis atau di luar cakupan fallback Nginx (beranda dan sembilan URL dasar kanal) mengikuti TTL atau purge operator. Tab yang terbuka melihat susunan kanal baru setelah muat ulang penuh karena navigasi global bertahan selama InstantClick. Tampilan mobile belum diperiksa di browser.

### Verifikasi

- `bundle exec rspec spec/i18n_spec.rb`: 4 contoh, 0 gagal.
- `bundle exec rspec spec/requests/opini spec/services/opini spec/helpers/opini spec/tasks spec/views spec/requests/stories* spec/requests/tags_spec.rb`: 0 contoh berjalan, 103 galat pemuatan karena sandbox menolak soket PostgreSQL. PostgreSQL sementara di `/tmp` juga ditolak saat membuka soket. Smoke test Rails dengan pengganti penyimpanan lulus 7 pemeriksaan, termasuk HTML, urutan kanal, ambang 29/30, dan instruksi bantuan. Simpan konfigurasi di PostgreSQL dan request penuh masih perlu diverifikasi.
- `yarn test --runInBand --coverage=false --runTestsByPath app/javascript/packs/__tests__/opiniChannelBar.test.js app/javascript/packs/__tests__/opiniHome.test.js app/javascript/packs/__tests__/opiniArticle.test.js`: 25 tes, 0 gagal.
- `yarn test --runInBand --coverage=false app/javascript/packs/__tests__` menjalankan suite luas karena skrip package menambahkan path bawaan. Hasilnya 1.705 lulus dan 46 gagal, yakni 45 baseline di tujuh suite dan satu timeout `DateRangePicker`. Ulang terarah `yarn test --runInBand --coverage=false --runTestsByPath app/javascript/crayons/formElements/DateRangePicker/__tests__/DateRangePicker.test.jsx`: 16 lulus, 0 gagal.
- `bundle exec rubocop --cache false` pada 18 berkas lulus tanpa offense. `bundle exec erb_lint` pada 6 ERB lulus. `yarn build` dan `RAILS_ENV=test bin/rails assets:precompile` lulus. CSS hasil precompile memuat satu kolom secara default dan dua kolom saat sidebar ada pada layar lebar. Aset precompile yang tidak dilacak dibersihkan.
- Review terpisah tidak menemukan Critical. Tiga temuan Important diperbaiki dan diperiksa kembali, yaitu serialisasi penulisan konfigurasi, pengulangan purge, dan instruksi Program Topik.

### Verifikasi orkestrator (setelah worker)
- `bundle exec rspec spec/requests/opini spec/services/opini spec/helpers/opini spec/views spec/i18n_spec.rb spec/requests/stories* spec/models/article_spec.rb spec/models/opini spec/validators spec/tasks spec/requests/articles_spec.rb spec/requests/tags_spec.rb`: 1901 contoh, 0 gagal, 1 pending lama.
- Perbaikan orkestrator: spec Sprint 2C (`sprint2c_cards_spec.rb`) kini men-stub `Opini::Home::Queries.ranking_widgets_visible?` agar widget peringkat sidebar tampil; spec Sprint 2D memakai `include ActiveSupport::Testing::TimeHelpers` (sebelumnya `travel` tidak tersedia).
- RuboCop 18 berkas bersih; erb_lint bersih; `yarn build` ok; `RAILS_ENV=test bin/rails assets:precompile` ok; Jest 45 gagal pada 7 suite = baseline.

## OD-18 - billboard di beranda Opini

**Akar masalah.** Beranda Opini memakai `app/views/opini/home/index.html.erb`, bukan `articles/index.html.erb` bawaan Forem. Template Opini tidak punya slot billboard dan tidak memuat pack `billboard`, sehingga billboard yang sudah benar di data (mis. `/bb/feed_first` mengembalikan unit) tidak pernah dirender. Selain itu hero tanpa picks (hanya headline) menyisakan kolom kanan kosong karena grid tetap dua kolom.

**Berkas yang diubah (semua ditandai "Fork Opini Portal (OD-18)").** Semuanya berkas fork Opini, tidak ada inti Forem selain tidak menyentuh `BillboardsController`:
- `app/views/opini/home/index.html.erb`: pack `billboard` dan slot `feed_first` (hanya halaman 1, di luar `[data-opini-feed]` agar tidak diganti pengalih tab).
- `app/views/opini/home/_hero.html.erb`: tanpa picks, render `<aside class="opini-hero__side">` berisi slot `sidebar_right` dan cadangan server-side "Terpopuler Pekan Ini" (atau "Tulisan Terbaru"), kartu compact, maks 4, tanpa tulisan hero. Modifier `opini-hero--solo` bila cadangan juga kosong.
- `app/views/opini/home/_sidebar.html.erb`: slot `sidebar_right_second` dan `sidebar_right_third` di luar blok `cache`; `sidebar_right` di atas sidebar hanya bila hero punya picks (dari `Queries.displayed_ids[:hero].size > 1`) atau pada halaman >= 2 (hero tidak ada).
- `app/services/opini/home/queries.rb`: `hero_side_fallback` (hanya ID kecil di Rails.cache).
- `app/assets/stylesheets/opini/_home.scss`: `.opini-hero__side`, `--solo`, `.opini-home__feed-bb`, dan gaya billboard di sidebar/mobile. Cadangan disembunyikan murni CSS lewat `:has([data-display-unit])`.
- `config/locales/views/opini/{id,en,fr,pt}.yml`: kunci `views.opini.hero.latest_title`.
- Spec: `spec/requests/opini/home_spec.rb` (7 contoh baru), `ux3_discovery_spec.rb` (selektor dipersempit ke `.opini-sidebar`, karena cadangan hero kini juga memuat daftar populer).

**Keputusan.** Mekanisme async Forem (`data-async-url` + pack `billboard`) dipakai, jadi HTML identik untuk semua pengunjung dan aman di cache edge/fragment. Tidak ada migrasi dan tidak ada rake task data.

**Dampak merge.** Rendah: hanya berkas `opini/*` dan locale fork. Tidak ada perubahan inti Forem.

**Belum didukung di beranda Opini:** `feed_second`, `feed_third`, `home_hero`.

**Risiko.** Sidebar (`<aside>`) hanya dirender bila ada widget; bila tidak ada widget, slot `sidebar_right*` di sidebar juga tidak tampil. Placement `/bb/...` tergantung ENV `BILLBOARD_URL_COMPONENT`.

**Hasil tes.** `bundle exec rspec spec/requests/opini spec/services/opini spec/helpers/opini spec/requests/stories* spec/requests/billboards_spec.rb spec/i18n_spec.rb`: 1114 contoh, 1 gagal (spec UX-04a, selektor diperbaiki). Dijalankan ulang oleh orkestrator: `spec/requests/opini spec/services/opini spec/helpers/opini spec/requests/stories spec/requests/stories_show_spec.rb spec/i18n_spec.rb` 1007 contoh, 0 gagal; `spec/requests/billboards_spec.rb spec/requests/articles_spec.rb` 38 contoh, 0 gagal. Belum diverifikasi visual di browser; BELUM di-deploy (menunggu persetujuan user). RuboCop dan erb_lint bersih; `yarn build` dan `RAILS_ENV=test bin/rails assets:precompile` ok.

## OD-19 Fase 1 - section beranda dan pengaturan admin

Lingkaran story di atas beranda dan section kurasi di bawah feed (hanya halaman 1). Polling dan video dikerjakan di Fase 2 (bagian "OD-19 Fase 2" di bawah).

### Berkas baru (namespace opini / admin baru)
- Partial `app/views/opini/home/`: `_stories`, `_sections` (pembungkus urutan), `_picks`, `_channels`, `_liputan`, `_popular_grid`, `_topics`, `_section_header`. Tiap section punya fragment cache sendiri (5 menit), kunci memuat `Opini::Config.cache_token`. Tanpa data per-pengguna; HTML sama untuk semua pengunjung.
- `Opini::Home::Queries`: `channel_block_ids`, `popular_grid_ids`, `picks_ids`, `tags_by_slugs`, `topic_tags` (hanya ID kecil di Rails.cache; ID hero/Diangkat Kembali tidak diulang).
- `Admin::OpiniHomeController` + `app/views/admin/opini_home/show.html.erb`, rute `/admin/customization/opini_home`, entri menu "Beranda Opini".
- Spec: `spec/requests/opini/home_sections_spec.rb`, `spec/requests/admin/opini_home_spec.rb`, tambahan di `spec/services/opini/{config,home/queries}_spec.rb` dan `spec/tasks/opini_config_spec.rb`.

### Urutan beranda
Stories, Topik Tren, hero, Diangkat Kembali, banner Topik Pilihan (F10), body (feed + sidebar), lalu: Artikel Pilihan, blok per kanal utama, Liputan Khusus, Konten Populer, Ikuti Polling Ini, Tonton Video Populer (Fase 2), Simak Topik Pilihan.

### Berkas inti Forem yang disentuh (komentar "Fork Opini Portal (OD-19)")
- `config/routes/admin.rb`: satu baris rute `resource :opini_home`. Dampak merge: kecil (satu baris di scope customization).
- `app/models/admin_menu.rb`: satu `item` di scope customization. Label menu = nama item di-titleize (menu admin Forem tidak memakai i18n), jadi "Beranda Opini".
- `config/locales/controllers/admin/{id,en,fr,pt}.yml`: kunci `opini_home_controller.saved|invalid` untuk flash.
- `app/models/settings/opini.rb`, `app/services/opini/config.rb`: bagian fork, bukan inti upstream.
- Teks halaman admin berbahasa Indonesia langsung di view (pola halaman admin lain, mis. Billboard Placement Area Configs).

### Cara admin mengatur (tanpa deploy)
Admin > Customization > Beranda Opini. Kolom: kanal utama (6 slug), ambang widget peringkat, `story_tags` (maks 12), `liputan_tags` (maks 3), `topic_tags` (maks 12). Slug huruf kecil/angka, dipisah baris/koma/spasi; duplikat dibuang; `#` awal diabaikan. Semua divalidasi dulu, baru disimpan lewat `Opini::Config.set` (purge edge ikut). Tag yang belum ada hanya diberi peringatan dan dilewati saat render. Rake: `opini:config:status` dan `opini:config:set[story_tags,a,b]`.
Fallback bila kosong: story = 6 kanal utama; topik = tag `supported` non-kanal menurut `hotness_score`; Liputan Khusus dan Artikel Pilihan tersembunyi tanpa data. Catatan: Liputan Khusus dikurasi lewat halaman admin ini; deskripsi singkat tag dipakai sebagai ringkasan.

### Keputusan dan risiko
- Section hanya di halaman 1 supaya "Muat lagi" tidak terkubur. Artikel Pilihan memakai flag `featured` bawaan, satu per kanal resmi, tanpa tulisan hero; di situs kecil (featured <= 5, semua sudah tampil di hero) section ini tersembunyi.
- Blok kanal dan Liputan tidak mengulang hero, jadi kanal yang semua tulisannya sudah di hero ikut tersembunyi.
- Hasil query per kanal di-cache 5 menit; perubahan pengaturan langsung berlaku lewat kunci fragmen (token konfigurasi), bukan menunggu TTL.
- Tidak ada migrasi. Tidak bisa diverifikasi visual (tanpa browser): hanya spec HTML dan build aset.

## OD-19 Fase 2 - polling dan video

Dua section baru di bawah Konten Populer (hanya halaman 1): **Ikuti Polling Ini** dan **Tonton Video Populer**. Urutan akhir di bawah body: Artikel Pilihan, per kanal, Liputan Khusus, Konten Populer, Ikuti Polling Ini, Tonton Video Populer, Simak Topik Pilihan.

### Cara admin mengatur (ringkasan OD-19)
| Section | Menu / setting | Fallback bila kosong |
| :--- | :--- | :--- |
| Story (lingkaran) | Admin > Customization > Beranda Opini > `story_tags` (maks 12) | 6 kanal utama |
| Blok per kanal | Beranda Opini > `primary_channels` (6 slug) | 6 kanal resmi pertama |
| Artikel Pilihan | Tandai tulisan "featured" (bawaan Forem / panel kurasi) | Tersembunyi |
| Liputan Khusus | Beranda Opini > `liputan_tags` (maks 3); ringkasan = deskripsi singkat tag | Tersembunyi |
| Konten Populer | Otomatis (skor 7 hari, lengkapi 30 hari) | Tersembunyi bila < 3 |
| Ikuti Polling Ini | Otomatis: tulisan terbit terbaru yang punya poll (liquid `{% poll %}` di editor) bertipe pilihan tunggal/ganda dengan >= 2 opsi. Tidak ada pengaturan | Tersembunyi |
| Tonton Video Populer | Beranda Opini > "Video populer" (`video_urls`, maks 8): satu baris `URL` atau `URL \| Judul`. Rake: `opini:config:set[video_urls,"https://youtu.be/ID | Judul"]` | Tersembunyi |
| Simak Topik Pilihan | Beranda Opini > `topic_tags` (maks 12) | Tag `supported` non-kanal menurut hotness |

### Berkas baru (namespace opini; bukan inti Forem)
- `app/views/opini/home/_poll.html.erb`, `_videos.html.erb` (fragment cache 5 menit, kunci memuat `Opini::Config.cache_token`; tanpa data per-pengguna).
- `app/services/opini/videos.rb`: parsing ketat + `Entry` (id, vertical, title; `watch_url` dan `thumbnail_url` dibangun dari ID).
- `app/javascript/packs/opiniVideos.js` (klik-untuk-memutar), diimpor `opiniHome.js`. Catatan: karena berada di `packs/`, esbuild ikut membuatnya sebagai entry sendiri (`opiniVideos.js`, tidak dimuat siapa pun; tidak berbahaya).
- Spec: `spec/services/opini/videos_spec.rb`, `spec/requests/opini/home_polls_videos_spec.rb`, `app/javascript/packs/__tests__/opiniVideos.test.js`; tambahan di `spec/services/opini/{config,home/queries}_spec.rb`, `spec/requests/admin/opini_home_spec.rb`, `spec/tasks/opini_config_spec.rb`.

### Berkas fork yang diubah
`Settings::Opini` (key `video_urls`, pemisah baris), `Opini::Config` (`parse("video_urls")`, `join_rake_args`), `Opini::Home::Queries.poll_article_id`, `Admin::OpiniHomeController` + view (textarea video), `opiniHome.js` (delegasi klik video), `_home.scss`, `lib/tasks/opini_config.rake`, `_sections.html.erb`, locale `views/opini/{id,en,fr,pt}.yml`. Tidak ada berkas inti Forem baru yang disentuh, tidak ada migrasi.

### Ikuti Polling Ini
- `Queries.poll_article_id` memakai `Poll` bawaan (`single_choice`/`multiple_choice`, >= 2 baris `poll_options` dihitung langsung, tulisan lewat `base` = terbit, skor di atas ambang feed). Poll survei (tanpa `article_id`), `scale`, `text_input` diabaikan. Hasil `[article_id, poll_id]` di Rails.cache 10 menit.
- Pratinjau saja: pertanyaan dari `prompt_markdown` (teks polos, di-escape ERB; `prompt_html` TIDAK dipakai), maks 6 opsi lalu "dan N opsi lain", judul tulisan + penulis, tautan `ARTIKEL#poll_<id>` (id yang dibuat liquid tag poll). Tanpa `<form>`/`<input>`, tanpa status memilih, dan jumlah suara sengaja TIDAK ditampilkan (fragmen ter-cache dan angka bisa basi; nilai tambahnya kecil).

### Tonton Video Populer
- **Keputusan sumber (orkestrator):** daftar URL YouTube isian admin di `Settings::Opini.video_urls`. Alasan: nol perubahan inti, tanpa model/migrasi, admin mengatur tanpa deploy, tanpa panggilan jaringan ke YouTube saat render (judul diisi admin, kosong = label umum i18n), tidak bergantung parsing isi artikel.
- **Alternatif ditolak:** (1) artikel bertag berisi liquid tag youtube: butuh parsing `processed_html` (mahal, rapuh) atau kolom baru; (2) upload video vertikal: Forem tidak punya fitur itu.
- Validasi (`Opini::Videos.parse`): host `youtube.com`, `www.`, `m.`, `youtu.be`, `youtube-nocookie.com` (www opsional); bentuk `watch?v=ID`, `youtu.be/ID`, `shorts/ID`, `embed/ID` (nocookie hanya embed); ID `\A[A-Za-z0-9_-]{11}\z`; https/http tanpa userinfo dan tanpa port khusus; judul maks 100 karakter tanpa karakter kontrol; maks 8 video unik; duplikat ID dibuang (yang pertama menang); pesan galat menyebut nomor baris. Disimpan kanonik: `https://www.youtube.com/watch?v=ID | Judul` atau `.../shorts/ID | Judul` (Shorts = rasio 9:16).
- Render dari nilai tersimpan diparse ulang (`Opini::Videos.entries`), baris tidak valid dilewati; URL tautan/thumbnail selalu dari ID tervalidasi. Kartu: `<a target=_blank rel="noopener noreferrer" data-opini-video data-opini-video-vertical>` + thumbnail `img.youtube.com/vi/ID/hqdefault.jpg` (lazy, aspect-ratio) + ikon putar SVG inline + judul. Mobile: scroll-snap horizontal; desktop: grid 4 kolom.
- JS: klik biasa mengganti kartu dengan `<iframe src=youtube-nocookie.com/embed/ID?autoplay=1&rel=0&playsinline=1>` (ID divalidasi ulang di klien). Ctrl/Cmd/Shift/Alt-klik dan tombol non-utama membuka tab seperti biasa. Satu video aktif; memutar yang lain mengembalikan yang sebelumnya ke thumbnail. Tidak ada iframe/skrip pihak ketiga sebelum klik. Pemutar punya tombol tutup (×) dan Escape yang mengembalikan kartu dan fokus ke tautan asli.
- Thumbnail dimuat dari `img.youtube.com` saat halaman dilihat (pihak ketiga, IP pengunjung terlihat oleh Google); dipasang `referrerpolicy="no-referrer"` dan `alt=""` (dekoratif, judul sudah ada di teks kartu).
- Tinjauan kode independen: tidak ada temuan Critical; Important (tombol tutup, referrer thumbnail) dan Minor (typo spasi JS, karakter format Unicode di judul, `Article.published` di poll) sudah diperbaiki.
- **CSP:** aplikasi tidak menetapkan CSP global (`config/initializers/content_security_policy.rb` seluruhnya dikomentari). CSP yang ada hanya `frame-ancestors` (SetSubforem, auth pass) dan untuk embed halaman/organisasi, bukan beranda. Jadi iframe youtube-nocookie dan gambar img.youtube.com tidak diblokir dan tidak ada perubahan CSP; ada spec yang menjaga beranda tanpa `default-src/frame-src/img-src`. Bila nanti edge/CDN menambah CSP, izinkan `frame-src https://www.youtube-nocookie.com` dan `img-src https://img.youtube.com`.

### Risiko / catatan
- Tidak bisa diverifikasi visual (tanpa browser): hanya spec HTML, Jest, dan build aset. Cek tampilan 9:16 dan scroll-snap di perangkat nyata sebelum rilis.
- Thumbnail memanggil `img.youtube.com` (pihak ketiga) saat gambar terlihat; iframe baru dimuat saat klik.
- Rake memecah argumen di koma: untuk `video_urls` argumen yang tidak diawali `http(s)://` disambung kembali ke judul; judul berkoma lebih aman diisi lewat halaman admin.
- ESLint tidak dijalankan di sesi ini (perintah butuh persetujuan); Jest dan `yarn build` lulus.

### OD-19 Deploy staging (14 Des 2026)
- Commit yang di-deploy: `43ca26b2b` (berisi `a1cef06f5` fase 1 dan `1df2b8984` fase 2). App Coolify staging `tvgcjwg8vq3bvynybd8ee63n` saja.
- Deployment `swalc3jkghiitivkiif0ykfe`: selesai (status finished) pukul 15:37 WIB. Build sukses, tanpa perbaikan.
- Smoke test (curl --resolve ke 168.110.210.173):
  - `/` 200, `/latest` 200.
  - Lingkaran story tampil: 6 lingkaran (fallback kanal utama: opini, nasional, ekonomi, teknologi, humaniora, budaya), semua `/t/<kanal>` 200.
  - Blok kanal tampil untuk Ekonomi & Bisnis, Teknologi & Digital, Humaniora & Sosial (Opini, Nasional & Publik, Budaya & Gaya Hidup belum punya artikel di luar hero sehingga disembunyikan).
  - Konten Populer tampil (3 artikel, sesuai jumlah data).
  - Belum tampil: Artikel Pilihan, Liputan Khusus, Ikuti Polling Ini (belum ada artikel ber-poll), Tonton Video Populer (`video_urls` kosong), Simak Topik Pilihan (`topic_tags` kosong dan tidak ada tag supported non-kanal yang lolos).
  - Slot billboard OD-18 lengkap: `sidebar_right`, `feed_first`, `sidebar_right_second`, `sidebar_right_third`; `/bb/feed_first` 200.
  - Atribusi footer "Dibangun di atas Forem" utuh; LICENSE tidak berubah.
  - `/admin/customization/opini_home`: 404 untuk anonim (perilaku admin Forem). Lewat runner dengan sesi admin: 200 dan form tampil; route GET/PATCH terdaftar.
- Log Rails web tidak tersedia lewat API Coolify (hanya log Sidekiq; `log/production.log` kosong). Log Sidekiq tanpa error. Tidak ada respons 5xx pada smoke test.
- Tidak ada konfigurasi atau konten yang diisi/diubah.

## Sesi lokal 17 Des 2026 - menjalankan aplikasi

- Membaca bagian OD-19 pada akhir `docs/HANDOFF.md`, `docs/rencana.md`, dan `docs/spesifikasi-modifikasi.md`. Tidak ada perubahan kode atau konfigurasi staging.
- Repo utama di `D:\SEHA\RumahKetan\Opini\opini-portal`, branch `staging` pada `83064a6` sebelum catatan ini. Clone awal penuh gagal karena koneksi reset; clone ulang `--branch staging --single-branch --depth 1` berhasil.
- Runtime lokal dijalankan dari salinan sementara WSL Ubuntu di `/home/seha/opini-portal-run` karena Rails yang membaca repo pada `/mnt/d` tertahan oleh I/O lintas filesystem. Salinan ini bukan sumber commit; catatan ini di-commit dari repo utama.
- WSL: Ruby 3.3.14 dipasang lewat RVM, Node 22.24.0 lewat nvm, Bundler 2.4.17 memasang 411 gem, dan Yarn 4.1.0 memasang paket frontend. PostgreSQL 16 lokal dengan ekstensi `vector` dan Redis sudah aktif. `.env` lokal (diabaikan Git) menggunakan Unix socket PostgreSQL; tidak ada kredensial yang di-commit.
- `bundle exec rails db:prepare` membuat database, tetapi seed awal berhenti karena `node_modules/ahoy.js` belum ada. Sesudah `yarn install`, `bundle exec rails db:seed` selesai. `yarn build` lulus.
- `bundle exec rails server -p 3000 -b 0.0.0.0` dan `bundle exec sidekiq` berjalan di WSL. `curl http://localhost:3000/` dari Windows mendapat HTTP 200. Server tersedia di `http://localhost:3000/` selama proses WSL tetap hidup.
- Untuk menyalakan ulang dari salinan WSL: jalankan `bundle exec rails server -p 3000 -b 0.0.0.0` dan `bundle exec sidekiq` dengan RVM Ruby 3.3.14 aktif. Data dan aset lokal berada di salinan WSL, bukan repo utama. Belum ada pemeriksaan visual desktop/mobile pada sesi ini.

## Sesi lokal 17 Des 2026 - konfigurasi Opini dan data demo

- Semua task dijalankan berurutan dari root salinan runtime `/home/seha/opini-portal-run` di WSL Ubuntu; ini mengubah database development lokal saja, bukan staging. `opini:setup` menerapkan branding, sembilan kanal, navigasi, halaman, locale dan flag dasar (`opini_home`, `opini_article`, `opini_editor`, `opini_profile`, `opini_channel_mod`). SMTP lokal tetap nonaktif karena ENV belum lengkap.
- `opini:curation:enable opini:reactions:enable opini:programs:enable opini:badges:enable opini:kinds:enable opini:badges:setup` berhasil; flag F8–F12 aktif dan halaman/lencana pendukung tersedia. `opini:uiux:apply` menerapkan tiga tautan bantuan (Kriteria Kurasi, Program Topik Pilihan, Lencana Penulis Terpercaya); langkah lain melaporkan tidak ada perubahan atau tidak berlaku di lokal.
- Pemanggilan awal `opini:demo` gagal pada artikel pertama: flag `opini_article_kinds` mewajibkan jenis tulisan saat terbit, sementara task demo belum mengisinya. Perbaikan di `lib/tasks/opini_demo.rake`: setiap artikel demo terbit diberi `opini_kind: "opini"`. Task ini milik fork, tanpa perubahan kode inti Forem atau aset. Risiko merge upstream terbatas pada berkas task fork tersebut.
- Tes regresi baru `spec/tasks/opini_demo_spec.rb` membuktikan task gagal saat flag jenis tulisan aktif sebelum perbaikan dan lulus sesudahnya (1 contoh, 0 gagal). RuboCop pada kedua berkas lulus. `opini:demo` lalu berhasil membuat 10 artikel lintas kanal dan satu draf, serta mengisi profil penulis.
- `bin/rails runner "Rails.cache.clear"` berhasil. Rails server di port 3000 di-restart; Sidekiq tetap berjalan. Pemeriksaan dari Windows ke `http://localhost:3000/` mendapat HTTP 200. Pemeriksaan visual desktop/mobile belum dilakukan.

## Penyegaran tampilan editorial

- Referensi pola jelajah: [beranda Kumparan](https://kumparan.com/). Di Opini Portal, kanal dan topik mengantar pembaca ke panel sorotan berwarna biru tinta dengan judul serif dan daftar Sorotan lainnya. Artikel Pilihan tampil sebelum Arus Tulisan jika tersedia. Kanal, Liputan Khusus, Konten Populer, polling, video, dan topik pilihan tetap di bagian jelajah setelah feed. Blok kurasi berlaku di halaman pertama.
- `app/views/opini/home/{index,_hero,_hero_pick,_sections}.html.erb` mengatur hierarki tersebut dan memberi daftar pendamping judul yang dapat dibaca pembaca layar. `app/assets/stylesheets/opini/_home.scss` merapikan navigasi, filter, dan kartu feed. Kartu bergambar memakai thumbnail di samping judul. Kartu tanpa gambar memakai ruang yang tersedia untuk teks.
- `app/views/stories/tagged_articles/index.html.erb` menambahkan satu kelas untuk header kanal resmi. Ini titik merge di template inti Forem. `app/assets/stylesheets/opini/_channels.scss` dan `_article.scss` menyesuaikan judul kanal, skala judul artikel, dan pemisah metadata penulis. Label baru diterjemahkan ke locale id, en, fr, dan pt.
- Pemeriksaan browser lokal memakai tampilan desktop dan viewport ponsel 390 px. Beranda, kanal Opini, dan satu halaman baca tidak melampaui lebar layar pada ukuran ponsel. Menu Lainnya membuka tiga kanal tambahan. Tautan kanal dan artikel, tombol Escape pada menu, serta filter Terpopuler diperiksa. Visual memakai gambar artikel dari database development yang sudah tersedia.
- RSpec untuk section beranda, kurasi, halaman baca Sprint 2A, dan i18n lulus dengan 33 contoh di database uji tanpa seed. Lint pada empat template beranda yang berubah lulus.
- Rilis memerlukan build aset standar untuk CSS dan template. Tidak ada perubahan database atau kebutuhan task konfigurasi tambahan.

## Analisis adopsi fitur Kumparan

- Perbandingan menu dan fitur Kumparan dengan implementasi Opini Portal dicatat di [analisis-kumparan.md](analisis-kumparan.md). Analisis membedakan fitur yang sudah ada di kode, penyesuaian kecil, dan pengembangan baru.
- Prioritas usulan adalah Opini & Cerita lintas kanal, halaman Topik dan Liputan Khusus, serta akses langsung ke tulisan terbaru. Fitur Mengikuti dapat dilanjutkan setelah ada cukup penulis dan topik aktif. Pembaruan langsung, audio rutin, dan premium memiliki prasyarat operasional redaksi.
- Sesi ini menghasilkan usulan dan dokumentasi. Belum ada implementasi fitur baru.

## Tahap awal navigasi editorial dan Liputan Khusus

- Menu utama memuat Beranda, Terbaru, Opini & Cerita, dan Topik. Bilah kanal resmi dan Lainnya tetap di bawah menu. Terbaru menuju `/#tulisan` dan memakai Arus Tulisan yang sudah ada. Sorotan menu mengikuti pergantian halaman, filter beranda, dan navigasi kembali.
- `/opini-cerita` mengumpulkan Opini, Pengalaman, dan Fiksi terbit lintas kanal pada subforem yang sedang dilihat. Pembaca dapat menggabungkan filter jenis dengan Terbaru atau Pilihan. Tulisan lama tanpa jenis dan tulisan Fakta tetap dapat ditemukan melalui beranda atau kanal. Menu dan halaman membutuhkan flag `opini_home` serta `opini_article_kinds`.
- `/topik` menampilkan tag Liputan Khusus yang sudah memiliki tulisan publik. `/topik/:slug` menampilkan ringkasan tag, tanggal tulisan terakhir, tulisan terbaru, dan tombol Ikuti bawaan Forem. Atur tag melalui Admin > Customization > Beranda Opini > Liputan Khusus (`liputan_tags`, maksimal tiga). Blok Liputan Khusus di beranda menautkan ke halaman baru. Kedua rute Topik membutuhkan flag `opini_home`.
- Berkas inti yang disentuh adalah `config/routes.rb` untuk tiga rute sebelum rute generik profil, dan `app/assets/stylesheets/views.scss` untuk impor gaya. Perilaku baru ada di `app/controllers/opini/discovery_controller.rb`, `app/views/opini/discovery/`, partial kanal/Liputan Khusus, dan js `opiniChannelBar` serta `opiniHome`. Rilis memerlukan build aset standar. Tidak ada migrasi atau perubahan konfigurasi staging.
- Review menemukan bahwa cache halaman publik perlu ikut dibersihkan saat flag jenis tulisan berubah. Respons yang merender navigasi kini menyertakan surrogate key jenis tulisan, termasuk saat flag mati. Tes request memeriksa halaman publik pada kedua keadaan flag.
- Preview WSL menggunakan tag demo `analisis` dan `komunitas`. Diperiksa di browser desktop dan ponsel 390 px: menu Beranda/Terbaru, filter Pilihan lintas lima kanal demo, indeks Topik, detail liputan dan tombol Ikuti. Indeks kosong juga diperiksa sebelum tag demo ditetapkan. RSpec 20 contoh dan Jest 15 tes lulus. Lint ERB dan RuboCop untuk berkas terkait lulus.

## Feed Mengikuti

- Pengguna yang masuk dapat membuka **Mengikuti** dari menu akun di dekat Daftar Bacaan. Rute `/mengikuti` tersedia ketika flag `opini_home` aktif. Halaman kosong mengarahkan pembaca ke tulisan terbaru dan Topik. **Kelola ikutan** membuka dasbor Forem.
- Feed menggabungkan tulisan publik terbaru pada subforem aktif dari penulis dan tag yang diikuti. Kanal resmi dan topik memakai mekanisme ikuti tag Forem yang sama. Satu artikel tampil sekali meski cocok lewat beberapa ikutan. Urutan berdasarkan tanggal terbit lalu ID, dengan paginasi. Artikel dari penulis yang diblokir pembaca dan artikel dengan tag yang disembunyikan dikeluarkan.
- `Opini::FollowingFeed` mengambil ikutan berdasarkan akun aktif. Respons `/mengikuti` memakai `Cache-Control: no-store`. Tautan menu dan paginasi memakai navigasi penuh agar daftar dimuat ulang dengan keadaan ikutan terbaru.
- Titik merge Forem ada di `config/routes.rb`, `config/initializers/reserved_words.rb`, dan `app/views/layouts/_nav_menu.html.erb`. Rute `mengikuti` dicadangkan karena tidak terdeteksi otomatis di dalam scope locale. Pemeriksaan database lokal menemukan bahwa nama ini belum dipakai. Controller, query, dan tampilan berada di namespace Opini. Rilis tidak memerlukan migrasi.
- Browser lokal diuji dengan akun preview tersendiri yang mengikuti satu penulis, satu kanal, dan satu topik. Feed menampilkan tujuh kartu berbeda dengan tanggal menurun. Tautan Kelola ikutan dan akses kembali melalui menu akun berfungsi. Halaman ponsel 390 px tidak melampaui lebar layar. Akun preview dan ikutan hanya ditambahkan ke database development WSL.
- RSpec mengikuti, discovery, dan i18n lulus dengan 13 contoh. Tes mencakup akses tamu, isolasi antar akun, pembaruan setelah berhenti mengikuti, tag tersembunyi, dan paginasi. RuboCop serta lint ERB pada berkas terkait lulus.

## Ajakan menulis dari Topik Pilihan

- Banner Topik Pilihan di beranda menampilkan ajakan dari pengaturan Campaign apabila diisi. **Tulis tentang topik ini** membuka `/new/<tag>` dengan tag utama yang sudah terisi dan dapat disunting. Pengunjung yang belum masuk diarahkan ke alur masuk pada URL tersebut. Tautan Tulis hanya tampil jika tag masih ada.
- Editor menyesuaikan petunjuk ketika tag sudah diisi. Titik merge Forem ada di `app/controllers/articles_controller.rb` dan `app/views/articles/new.html.erb`. Builder menerima versi editor yang benar-benar ditampilkan, termasuk saat editor Opini memaksa v2 untuk akun dengan preferensi v1. Label tersedia dalam id, en, fr, dan pt.
- Topik memakai flag `opini_programs` dan konfigurasi Campaign yang sudah ada. Tidak ada migrasi. Setelah deploy aset standar, `bin/rails 'opini:uiux:apply[dry_run]'` dan `bin/rails opini:uiux:apply` dapat menyegarkan satu butir standar di `/program-topik` sambil mempertahankan teks redaksi lain.
- Preview development WSL memakai contoh **Ruang Komunitas** dengan tag `komunitas`. Klik dari beranda membuka editor akun preview dengan chip tag `#komunitas`. Panduan `/program-topik` mengembalikan HTTP 200 dengan petunjuk baru setelah task diterapkan secara lokal.
- RSpec Program Topik, editor, jenis tulisan, dan task UI/UX lulus dengan 141 contoh. Lint ERB dan RuboCop pada berkas fork serta spec lulus. RuboCop masih melaporkan tiga temuan lama di metode `ArticlesController#feed`, yang juga muncul pada versi sebelum perubahan ini.

## Uji staging Topik Pilihan, 18 Des 2026

- Beranda staging DikabarinAja terbuka pada desktop 1280 px dan ponsel 390 px. Banner Topik Pilihan dan tombol **Tulis tentang topik ini** tidak tampil pada kedua ukuran. Indeks `/topik` menampilkan "Belum ada liputan khusus yang terbit."
- Admin Feature Flags menunjukkan `opini_programs` aktif untuk semua pengguna. Form Campaign tidak tampil di halaman Config admin. Bundel `views` yang dilayani staging memuat gaya banner lama tetapi belum memuat aturan `.opini-topic__prompt` dari commit `519be3e`. Cocokkan versi aktif di Coolify dan deploy commit tersebut atau versi lebih baru dari `staging` bila diperlukan.
- Rute `/mengikuti` mengarahkan tamu ke autentikasi. Pada sesi yang masuk, judul, tautan **Kelola ikutan**, dan kondisi kosong tampil pada kedua viewport tanpa luapan horizontal.
- Alur klik Tulis, simpan draf, terbit, dan verifikasi artikel di halaman topik serta Mengikuti masih tertunda. Sesudah versi deploy dikonfirmasi, periksa Campaign dari container `web` dengan `bin/rails opini:programs:status` dan aktifkan tema uji bila belum ada. Pemeriksaan ini tidak membuat draf atau artikel maupun mengubah konfigurasi staging.

### Hasil uji sesudah redeploy

- Coolify menandai deployment `zyrh8piqap8zskikmbkxfee1` dari commit `20447cd` sebagai **Finished**. Portal sempat mengembalikan HTTP 503 saat pergantian kontainer, kemudian beranda kembali terbuka dengan CSS ajakan menulis. `opini:programs:status` di kontainer `web` menunjukkan flag aktif dan belum ada Campaign aktif.
- Tema uji **Ruang Komunitas** diaktifkan di staging dengan tag `komunitas` dan masa tayang satu pekan. Tag `komunitas` juga ditambahkan ke kolom Liputan Khusus yang sebelumnya kosong. Pada tampilan ponsel 390 px, tombol **Tulis tentang topik ini** membuka editor dengan chip tag `#komunitas` dan tanpa luapan horizontal.
- Sesi akun staging yang tersedia menyimpan draf dengan kanal Humaniora & Sosial dan jenis Opini. Draf dibuka ulang dan data editor tetap memuat `humaniora, komunitas`. Tulisan uji kemudian diterbitkan dan tampil di [halaman tag](https://opini-staging.168.110.210.173.sslip.io/t/komunitas) serta [detail Topik](https://opini-staging.168.110.210.173.sslip.io/topik/komunitas).
- Artikel uji belum tampil di [Mengikuti](https://opini-staging.168.110.210.173.sslip.io/mengikuti) sebelum akun mengikuti `komunitas` dan muncul setelah tag diikuti. Detail Topik dan Mengikuti masing-masing menampilkan satu tautan artikel pada desktop 1280 px dan ponsel 390 px, tanpa luapan horizontal. Penulis dan pembaca diuji melalui akun staging yang sama. [Artikel uji](https://opini-staging.168.110.210.173.sslip.io/seha/uji-staging-ruang-komunitas-dan-catatan-warga-2de5) dibiarkan terbit untuk pemeriksaan ulang.
- Untuk pembanding, PostgreSQL, Redis, Sidekiq, dan Rails development dijalankan dari `/home/seha/opini-portal-run` di WSL. `/up` dan beranda lokal mengembalikan HTTP 200. Tema **Ruang Komunitas** dan tautan `/new/komunitas` tampil di [beranda lokal](http://localhost:3000/).

## Tanggapan pada halaman baca

- Bagian **Tanggapan** menempatkan tombol **Tulis tanggapan** di atas daftar, termasuk saat masih kosong. Editor menerima tulisan pemantik dari `source_id`. Tamu melihat alur masuk yang mempertahankan URL editor. Tulisan tanggapan menautkan kembali ke pemantik.
- Daftar memakai relasi F12 `opini_responds_to_id`. Tampil maksimal lima tanggapan langsung publik terbaru beserta jumlah total, judul, nama penulis, dan tanggal. Identitas penulis tanggapan ikut dalam kunci invalidasi cache halaman baca.
- Perubahan ada di partial halaman baca, layanan F12, gaya, dan terjemahan id, en, fr, serta pt. Fitur memakai flag `opini_article_kinds` dan build aset standar. Tidak ada migrasi.
- Preview WSL memakai tulisan **Merawat Ruang Bersama**. Pada desktop 1280 px dan ponsel 390 px, daftar menampilkan satu tanggapan terbit tanpa draf dan tanpa luapan horizontal. Tautan balik serta editor dengan pemantik terisi diperiksa di browser. Tanggapan yang diterbitkan lewat tombol di editor muncul di posisi pertama dan jumlahnya berubah dari satu ke dua. Data contoh hanya ada di database development lokal.
- RSpec jenis tulisan, program, editor, dan helper lulus dengan 50 contoh. RuboCop dan lint ERB pada berkas terkait lulus.

### Deploy dan uji Tanggapan di staging, 18 Des 2026

- Coolify menyelesaikan deployment `akyxlp8oedtsc1fsgkxrkino` dari commit `83f88f6` dalam 6 menit 36 detik. Status **Finished** dan kontainer `web` **Healthy**.
- Pada [tulisan pemantik uji](https://opini-staging.168.110.210.173.sslip.io/seha/uji-staging-ruang-komunitas-dan-catatan-warga-2de5), blok **Tanggapan** awalnya kosong. Klik **Tulis tanggapan** membuka `/new?source_id=15`, dan editor menampilkan judul pemantik. Sesi akun staging yang tersedia menerbitkan [tanggapan uji](https://opini-staging.168.110.210.173.sslip.io/seha/uji-staging-tanggapan-untuk-ruang-komunitas-4den) lewat tombol **Terbitkan**, dengan jenis Opini dan kanal Humaniora & Sosial.
- Di browser desktop 1280 px dan simulasi ponsel 390 px, pemantik menampilkan **Tanggapan (1)** dengan satu tautan, judul, nama penulis, dan tanggal. Tautan **Menanggapi** pada tanggapan membawa kembali ke pemantik pada kedua ukuran. Daftar dan halaman tanggapan tidak meluap secara horizontal. Tulisan uji tetap terbit di staging untuk verifikasi ulang.

## Notifikasi Tanggapan untuk penulis pemantik

- Saat tanggapan F12 pertama kali terbit, penulis pemantik menerima satu notifikasi dalam aplikasi. Notifikasi terbaru tampil di Semua dan Tulisan, menyebut penulis tanggapan, dan menautkan langsung ke artikel. Draf, edit, terbit ulang, tanggapan sendiri, dan kondisi pemblokiran oleh penerima tidak memicu pengiriman baru.
- Penerbitan langsung dan persetujuan F7 memakai callback simpan artikel yang sama. Jadwal mendatang diproses Sidekiq setelah terbit. Penanda `ContextNotification` dan kunci baris artikel menjaga pengiriman tetap tunggal walaupun job diulang atau notifikasi sudah dihapus dari kotak masuk. Unpublish dan pembersihan spam menarik notifikasi yang mengarah ke tulisan tersebut.
- Fitur memakai flag `opini_article_kinds`, tanpa migrasi. Setelah deploy, jalankan `bin/rails opini:kinds:schedule_response_notifications` untuk mengantrekan tanggapan masa depan yang sudah dijadwalkan sebelum fitur ini dipasang, bila ada. Mengulangi task tidak menggandakan notifikasi. Titik merge Forem meliputi model Article, Notification, ContextNotification, partial notifikasi artikel, dan layanan pembersihan spam. Terjemahan tersedia dalam id, en, fr, dan pt.
- Pemeriksaan browser lokal memakai akun penulis tanggapan `opini_preview_reader` dan penulis pemantik `opini_notif_pemantik`. Simpan draf menghasilkan nol notifikasi. Setelah terbit, penerima mendapat satu notifikasi dan tautannya membuka tanggapan yang tepat. Akun penulis tanggapan tetap tidak mendapat notifikasi Tanggapan untuk tulisan itu. Data QA hanya ada di database development WSL.
- RSpec notifikasi Tanggapan, F12, daftar notifikasi, job publikasi, dan pembersihan spam lulus. Tes mencakup persetujuan redaksi, jadwal, pembatalan jadwal sebelum terbit manual, terbit ulang, dan tanggapan sendiri. RuboCop pada berkas terkait yang bebas temuan baseline serta lint ERB lulus.

## OD-20 - banner slideshow bawah navbar

**Ringkasan.** Banner bergaya kumparan tepat di bawah baris kanal (di bawah `#active-broadcast`) pada semua halaman publik. Isinya Billboard bawaan Forem dengan placement baru `header_banner` (label "Header Banner (Semua Halaman / Slideshow)"). 0 billboard cocok: tidak ada wrapper sama sekali. 1 billboard: banner bersih tanpa panah/dot. 2+ billboard: slideshow (maks 8) autoplay 5 detik, jeda saat hover/fokus/tab tersembunyi/tombol jeda, panah, dot, swipe sentuh, ArrowLeft/ArrowRight, `prefers-reduced-motion` mematikan autoplay. Belum diverifikasi visual di browser; BELUM di-commit dan BELUM di-deploy.

**Cara admin mengatur.** Admin > Customization > Billboards > buat Billboard. Pilih placement "Header Banner (Semua Halaman / Slideshow)", isi konten (gambar bertaut disarankan), centang approved dan published. Beberapa billboard header banner aktif = slideshow. Tipe in house, community, maupun external semuanya valid. "Tampilkan ke" (semua / login / anonim) dihormati. Urutan slide: prioritas, lalu paling baru diubah. Placement ini juga tampil di daftar filter dan di konfigurasi area (tingkat tayang, kedaluwarsa cache) lewat mekanisme bawaan.

**Berkas baru (namespace opini, bukan inti).**
- `app/services/opini/header_banner.rb`: `any?` (cek murah, di-cache Rails 2 menit, sama untuk semua pengunjung) dan `billboards(user_signed_in:)` (approved and published, hormati kedaluwarsa, display_to, maks 8, urut priority DESC, updated_at DESC, id DESC; kosong bila `DISABLE_BILLBOARDS=yes`).
- `app/controllers/opini/header_banners_controller.rb`: `GET /header-banner`, turunan `BillboardsController` (hanya `show` diganti).
- `app/views/opini/_header_banner.html.erb`: markup carousel.
- `app/javascript/packs/opiniHeaderBanner.js` (+ `__tests__/opiniHeaderBanner.test.js`, 15 tes).
- `app/assets/stylesheets/opini/_header_banner.scss` (token tema Forem dan `--opini-*`, tanpa warna baru).
- Spec: `spec/models/billboard_header_banner_spec.rb`, `spec/services/opini/header_banner_spec.rb`, `spec/requests/opini/header_banner_spec.rb`.

**Berkas inti Forem yang disentuh (semua bertanda "Fork Opini Portal (OD-20)").**
- `app/models/billboard.rb`: `header_banner` ditambahkan di AKHIR `ALLOWED_PLACEMENT_AREAS` dan `ALLOWED_PLACEMENT_AREAS_HUMAN_READABLE` (indeks tetap sejajar; helper dropdown, filter admin, dan config per area otomatis ikut). Tidak memakai `home_hero` karena validasinya mewajibkan in_house. Dampak merge: konflik kecil bila upstream menambah area baru di akhir daftar.
- `app/views/layouts/application.html.erb`: 7 baris setelah `#active-broadcast`, hanya bila `!embedded_view? && Opini::Home.enabled? && Opini::HeaderBanner.any?`. Layout admin terpisah, jadi tidak ikut (dibuktikan spec).
- `config/routes.rb`: satu rute `/header-banner`.
- `app/assets/stylesheets/views.scss`: satu `@import`.
- `config/locales/views/opini/{id,en,fr,pt}.yml`: `views.opini.header_banner.*` (label aksesibilitas).
- `swagger/v1/api_v1.json`: enum `placement_area` bertambah `header_banner` (diedit manual, setara hasil `rswag:specs:swaggerize` untuk perubahan konstanta ini).
- `BillboardsController`, `billboard.js`, dan `billboardAfterRenderActions.js` TIDAK diubah.

**Keputusan cache dan async.** Layout hanya mengeluarkan placeholder `<div class="opini-hb-slot js-bb-c" data-opini-header-banner data-async-url="/header-banner">`. HTML-nya identik untuk semua pengunjung (tidak memakai `user_signed_in?`), jadi aman di cache edge dan fragment. Daftar slide diambil `billboard.js` (kelas `js-bb-c`, mekanisme bawaan) dari `/header-banner`: anonim mendapat respons edge-cached (`Surrogate-Control`, surrogate key `record_key` tiap billboard dan key respons billboard, TTL dari `BillboardPlacementAreaConfig.cache_expiry_seconds_for`, default 180 detik); pengguna login mendapat respons tanpa header cache publik (display_to berbeda). Status login dihitung dengan `viewer_signed_in?` bawaan `BillboardsController` (tanpa `current_user`). Pack `billboard` dan `opiniHeaderBanner` dimuat layout hanya bila banner ada. Bila halaman juga memuat pack `billboard` sendiri, guard `window._billboardChangeRegistered` mencegah pendaftaran ganda `InstantClick.on('change')`. Placeholder berada di shell di luar `#page-content`; pada tiap navigasi InstantClick `billboard.js` mengambil ulang slide dan `opiniHeaderBanner.js` (MutationObserver) menginisialisasi ulang.

**Pelacakan.** Setiap slide memakai unit `[data-display-unit].js-billboard` dengan `data-id`, `data-category-click`, `data-category-impression`, `data-context-type="home"`, `data-placement-area`, jadi `observeBillboards` mencatat impresi dan klik lewat `POST /bb_tabulations` seperti billboard lain. Slide non-aktif dibungkus elemen dengan atribut `hidden` (bukan pada unit, karena guard atribut di `billboard.js` menghapus atribut asing pada `.js-billboard`), sehingga tidak berpotongan dengan viewport dan impresinya baru tercatat saat slide tampil (setelah 200 ms terlihat, aturan bawaan). Impresi dicatat sekali per slide per muat halaman. Slide yang disembunyikan oleh preferensi "tampilkan sponsor" anggota dibuang dari putaran.

**Keterbatasan dan risiko.**
- Hanya `display_to` yang dihormati. Audience segment, tag, geo, kuota impresi per pengguna, browser context, dan special behavior (delayed/persistent/dismissal) TIDAK dipakai, karena respons dibagi lewat cache edge. Billboard dengan pengaturan itu tetap tampil sebagai slide biasa. Form admin billboard masih menampilkan kolom targeting itu untuk area ini (belum disembunyikan/divalidasi; ditunda agar tidak mengubah JS admin inti). Admin jangan mengisinya untuk `header_banner`.
- Konteks impresi dicatat sebagai `home` di semua halaman (nilai valid bawaan); statistik per halaman tidak dibedakan. Admin yang menyunting billboard tidak mem-purge edge selain lewat TTL.
- Perubahan di admin baru terlihat setelah TTL: cek `any?` 2 menit, respons edge sekitar 3 menit, dan HTML halaman yang di-cache edge (placeholder muncul/hilang) menunggu cache halaman habis atau di-purge. Billboard yang di-takedown mem-purge `record_key` lewat callback bawaan.
- Pergeseran tata letak: placeholder tanpa tinggi, jadi halaman bergeser satu kali saat banner tiba pada muat pertama. Gambar dibatasi tinggi 14rem (9rem di mobile). Tidak ada tinggi cadangan, agar tidak menyisakan ruang kosong untuk pengunjung yang tidak cocok dengan banner mana pun.
- Pada tiap navigasi InstantClick slideshow dimulai ulang dari slide 1 dan impresi baru dihitung (per tampilan halaman).
- Tanpa JS sama sekali tidak ada banner (HTML diisi async); bila hanya `opiniHeaderBanner.js` gagal, slide pertama tetap tampil dan slide lain tersembunyi.
- Isi billboard `raw`/HTML dirender seperti billboard bawaan (sanitasi dan shadow DOM isolation bawaan `billboard_body_html`). Label kustom di-escape ERB.
- Belum ada uji visual di browser (hanya spec Nokogiri dan Jest). Disarankan QA responsif di staging sebelum produksi.

**Hasil tes (lokal).**
- `bundle exec rspec spec/requests/opini spec/services/opini spec/requests/billboards_spec.rb spec/requests/admin spec/models/billboard_spec.rb spec/models/billboard_header_banner_spec.rb spec/i18n_spec.rb spec/helpers spec/controllers/admin/billboard_placement_area_configs_controller_spec.rb`: 2467 contoh, 0 gagal, 2 pending bawaan.
- `bundle exec rspec spec/requests/api/v1/docs/billboards_spec.rb spec/requests/api/v1/billboards_spec.rb`: 42 contoh, 0 gagal.
- `npx jest app/javascript/packs/__tests__`: 14 suite, 85 tes lulus (15 baru).
- RuboCop bersih pada berkas Ruby baru; temuan di `billboard.rb`/`routes.rb` adalah baseline lama. erb_lint bersih pada partial baru (temuan di `application.html.erb` adalah baseline). `yarn build` dan `RAILS_ENV=test bin/rails assets:precompile` ok (hasil `public/assets` dan `.sass-cache` dihapus).

## OD-21 - 404 pada tulisan menunggu tinjauan

**Laporan.** Saat tulisan menunggu tinjauan admin, halaman tulisan menampilkan "404 / PAGE NOT FOUND".

**Akar masalah (dibuktikan dengan spec yang gagal dulu).** `StoriesController#assign_article_show_variables` memberi 404 untuk artikel belum terbit kecuali `params[:preview] == article.password`. Pengguna login hanya dialihkan ke `?preview=` bila `ArticlePolicy#edit?` benar (penulis, admin/super admin, org admin). Tulisan yang ada di antrean tinjauan (`menunggu_tinjauan`/`perlu_revisi`/`ditolak`) berstatus belum terbit, sehingga setiap orang yang berhak melihatnya tetapi tidak lolos `edit?` kena 404:
- moderator kanal / super moderator yang bukan admin (peninjau resmi, `Opini::Review.can_review?`) membuka tulisan tanpa `?preview=`;
- co-author (kebijakan `edit?` hanya memeriksa `user_id`).
Penulis dan admin sudah dialihkan dengan benar (dibuktikan spec), jadi laporan paling mungkin dari peninjau/co-author, atau dari penulis yang membuka URL tanpa sesi login (anonim tetap 404 dan itu disengaja). Banner status tinjauan juga hanya ada untuk pemilik, sehingga admin yang dialihkan tidak melihat status apa pun.

**Titik masuk.**
| Titik masuk | Hasil sebelum | Sekarang |
| --- | --- | --- |
| Editor setelah simpan/ajukan (`current_state_path`, `articles#create/update`) | OK (sudah memakai `?preview=`) | tetap OK (spec) |
| Dasbor penulis (`article.current_state_path`) | OK | tetap OK (spec) |
| Notifikasi penulis (`edit_path`) | OK (membuka editor) | tetap OK (spec) |
| Notifikasi/antrean/detail tinjauan peninjau | OK (tidak menaut ke halaman tulisan) | tetap OK |
| `/<username>/<slug>` oleh penulis, admin | alih ke `?preview=` | sama, plus banner status untuk admin |
| `/<username>/<slug>` oleh moderator kanal / super moderator peninjau | **404** | alih ke pratinjau + banner peninjau |
| `/<username>/<slug>` oleh co-author | **404** | alih ke pratinjau + banner co-author |
| Anonim, pengguna lain, moderator kanal lain, user suspended/spam | 404 | tetap 404 (tanpa redirect, password tidak bocor) |

**Perbaikan.**
- `stories_controller.rb`: `opini_review_preview_viewer?` (flag `:opini_review` nyala, baris tinjauan berstatus terbuka, bukan peran spam/suspended; pemilik, co-author, atau `Opini::Review.can_review?`) dipakai bersama `can_edit_article?` lewat `can_edit_article_or_review_preview?`. Hanya dijalankan di jalur login setelah `unset_cache_control_headers`; respons redirect dan pratinjau `private, no-store`. Draf biasa (tanpa baris tinjauan) tidak berubah: moderator tetap 404, admin/penulis tetap dialihkan. Flag mati = perilaku upstream.
- `opini/review/_preview_banner.html.erb`: tiga varian (`data-review-viewer` = author/co_author/reviewer). Tautan "Buka editor" hanya untuk pemilik; peninjau mendapat "Buka detail tinjauan" (`/mod/tinjauan/:id`); co-author tanpa tautan (tidak berhak edit). Catatan internal tidak pernah ditampilkan.
- i18n `opini.review.preview.{co_author,reviewer}.*` dan `review_detail` di id/en/fr/pt.

**Berkas.** `app/controllers/stories_controller.rb` (inti Forem, 2 titik, bertanda "Fork Opini Portal (OD-21)"; dampak merge kecil: satu pemanggilan di `assign_article_show_variables` + dua method privat), `app/views/opini/review/_preview_banner.html.erb`, `config/locales/opini/review/ui.{id,en,fr,pt}.yml`, `spec/requests/opini/review_article_access_spec.rb`. Tanpa migrasi, tanpa perubahan JS.

**Privasi.** Password pratinjau hanya dikirim lewat redirect/URL ke pengguna login yang berhak; pengguna tak berhak mendapat 404 tanpa redirect. Banner hanya muncul untuk pemilik, co-author, dan peninjau berwenang (reviewer tidak boleh penulis/co-author).

**Risiko/sisa.** Reviewer yang membuka URL tulisan harus login; sesi kedaluwarsa tetap 404 (disengaja). Tidak ada uji visual di browser.

**Hasil tes (lokal).**
- `bundle exec rspec spec/requests/opini/review_article_access_spec.rb`: 35 contoh, 0 gagal (sebelum perbaikan: 15 gagal; dua tes ditambah setelah review kode). Review kode terpisah: tidak ada temuan Critical/Important. Sisa minor yang diterima: beberapa kueri kecil ekstra per tampilan pratinjau, password `?preview=` terlihat di URL peninjau (sama dengan perilaku upstream untuk penulis/admin), dan hak komentar/reaksi peninjau pada draf belum diverifikasi terpisah.
- `bundle exec rspec spec/requests/opini spec/services/opini spec/requests/stories spec/requests/articles* spec/requests/dashboard* spec/policies/article_policy_spec.rb spec/i18n_spec.rb`: 1359 contoh, 1 gagal: `spec/requests/dashboard_spec.rb:438` ("Delete" terdeteksi dari payload i18n komentar `comment_delete` di layout, bukan tombol hapus dasbor; tidak terkait OD-21 dan tidak menyentuh berkas yang diubah).
- RuboCop: berkas baru bersih; temuan di `stories_controller.rb` adalah baseline lama. erb_lint bersih pada banner.
- Verifikasi orkestrator: `spec/requests/dashboard_spec.rb:438` juga gagal pada HEAD bersih `ac0b4069e` (tanpa perubahan OD-21), jadi kegagalan lama yang tidak terkait.

## OD-22 - survei aktif di Ikuti Polling Ini

**Tujuan.** Survei aktif dari Admin > Kelola Survei (Survey bawaan Forem) tampil otomatis di section "Ikuti Polling Ini" beranda Opini.

**Perilaku (prioritas).**
1. Ada Survei aktif: kartu pratinjau berisi judul survei (tautan ke `/survey/:slug`), jumlah pertanyaan ("4 pertanyaan", pluralisasi i18n), prompt dan hingga 6 opsi dari poll pilihan pertama (single/multiple choice dengan >= 2 opsi, urut `position`) plus "dan N opsi lain". Bila semua poll berupa scale/text_input, hanya prompt poll pertama yang tampil (tanpa opsi). Tombol "Ikuti survei" menuju `/survey/:slug`.
2. Tanpa Survei aktif: perilaku lama (poll milik tulisan terbit terbaru; `Queries.poll_article_id` tidak berubah).
3. Keduanya tidak ada: section disembunyikan.

Syarat Survei: `active: true`, `slug` tidak nil/kosong, minimal satu poll. Bila ada beberapa, dipilih `created_at` terbaru lalu `id` terbesar (deterministik; mengedit survei lama tidak memindahkannya ke atas). Tetap pratinjau: tanpa form/input, tanpa jumlah suara/status per-pengguna, semua teks di-escape ERB, tanpa `current_user`.

**Cache.** `Queries.active_survey_id` menyimpan satu integer (atau `false` bila kosong) di Rails.cache dengan `SURVEY_TTL` 1 menit; fragment `_poll` tetap `SECTION_TTL` 5 menit dengan kunci lama. Perubahan aktif/nonaktif, judul, slug, atau poll terlihat paling lama sekitar 6 menit. Token `updated_at` tidak dipakai karena perubahan poll tidak menyentuh `surveys.updated_at`; TTL pendek lebih sederhana dan tanpa kueri tambahan. Partial memeriksa ulang `active?`, slug, dan poll setelah memuat survei, jadi ID basi tidak menampilkan survei yang sudah nonaktif di luar jendela fragment.

**Cara admin.** Admin > Kelola Survei: buat survei dengan minimal satu poll dan pastikan "active" aktif. Survei aktif terbaru muncul sendiri di beranda; nonaktifkan untuk kembali ke poll tulisan. Catatan: `SurveysController#show` tidak memeriksa `active`, jadi tautan langsung ke survei nonaktif tetap terbuka (perilaku bawaan Forem, tidak diubah).

**Berkas.** `app/services/opini/home/queries.rb` (`active_survey_id`, `SURVEY_TTL`), `app/views/opini/home/_poll.html.erb`, `app/assets/stylesheets/opini/_home.scss` (`.opini-poll__survey*`, `__count`), `config/locales/views/opini/{id,en,fr,pt}.yml` (`poll.survey_cta`, `poll.questions`), `spec/requests/opini/home_polls_videos_spec.rb`, `spec/services/opini/home/queries_spec.rb`. Tanpa migrasi, tanpa perubahan kode inti Forem (tidak ada dampak merge upstream).

**Hasil tes (lokal).**
- `bundle exec rspec spec/requests/opini spec/services/opini spec/i18n_spec.rb`: 1005 contoh, 0 gagal (sebelum implementasi: 12 spec baru gagal).
- RuboCop dan erb_lint bersih pada berkas baru/berubah; `yarn build` dan `RAILS_ENV=test bin/rails assets:precompile` ok (`public/assets` dan `.sass-cache` dihapus).
- Tidak ada uji visual di browser.

**Risiko/sisa (hasil review kode terpisah: tanpa Critical; satu Important sudah diperbaiki dengan tes ID basi dan penanda `false`).**
- Pemilihan hanya memakai `active`, slug, dan poll; `target_completion_date`/`target_response_count` tidak diperiksa, jadi survei yang targetnya sudah tercapai tetap tampil sampai admin menonaktifkannya. Admin tidak bisa memilih survei tertentu (aturan selalu "terbaru").
- Survei tidak dibatasi subforem (poll tulisan dibatasi); aman bila Opini satu subforem. Cache key memuat `subforem_id`.
- `includes(polls: :poll_options)` memuat semua opsi survei saat fragment kosong; dampak kecil.

## Deploy staging OD-20 s.d. OD-22 (18 Des 2026)
- Commit terdeploy: `f162a12ff` (berisi OD-20 `ac0b4069e`, OD-21 `5c1cc7f51`, OD-22 `f162a12ff`). App Coolify staging `tvgcjwg8vq3bvynybd8ee63n` saja.
- Deployment `nr2ssv0wirbq5tmw2yxbmp4l`: status finished pukul 15:32 WIB. Build sukses.
- Verifikasi HTTP (curl --resolve ke 168.110.210.173):
  - `/up` 200; `/` 200; `/events` 200; `/latest` 200; halaman artikel laporan OD-21 200.
  - Beranda: section "Ikuti Polling Ini" menampilkan survei aktif "Ekspektasi & Opini Komunitas: Avengers: Doomsday" (4 pertanyaan, pratinjau opsi, tombol "Ikuti survei"); `/survey/ekspektasi-opini-komunitas-avengers-doomsday-867f9228` 200. Widget "Kegiatan" dengan "DikabarinAja Live" tetap muncul. Slot billboard OD-18 lengkap. Lingkaran story 6. Atribusi footer Forem utuh. Tidak ada teks error.
  - `/header-banner` 200 dengan body kosong (belum ada billboard placement `header_banner` aktif), sehingga slot banner OD-20 belum muncul di halaman. Admin perlu membuat billboard dengan placement "Header Banner (Semua Halaman / Slideshow)" untuk mencobanya.
- Tidak ada cache yang dibersihkan dan tidak ada data/konfigurasi yang diubah.
