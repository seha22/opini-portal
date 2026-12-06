# Review F2 — Beranda editorial (`c8e4c70ec..2663509806`)

Cakupan: 36 berkas, +2558/−8. Review statis (membaca diff + kode terkait). Saya TIDAK menjalankan rspec/jest/rubocop, jadi status tes belum terverifikasi. Tidak ada berkas yang diubah selain laporan ini.

## Strengths
- Titik cabang tunggal dan sempit (`stories_controller.rb:258`, `return render_opini_home if opini_home?`). Dengan flag mati, `opini_home?` bernilai false dan jalur bawaan Forem tidak tersentuh. Perubahan inti hanya 3 baris + 1 include + 1 `&& !@opini_home` + 1 `@import`, dan dibenarkan di HANDOFF.
- Keamanan cache dijaga: tidak ada `current_user` / `session_current_user_id` di view atau helper baru. Kunci fragment memuat `user_signed_in?` (sesuai vary `X-Loggedin`) + `I18n.locale` + subforem + filter + page. CTA yang berbeda anon/login sengaja diletakkan di luar blok cache (`_sidebar.html.erb`, `_write_cta`).
- Hanya ID/tuple kecil yang masuk `Rails.cache`, bukan objek AR. `page` di-clamp 1..20 dan `filter` di-whitelist, sehingga ruang kunci cache dan ruang query terbatas (anti cache-splintering). `filter` dan `page` ada di `safe_params_list.vcl`.
- XSS: satu-satunya `html_safe` adalah literal statis `' aria-current="page"'` (`_feed_tabs.html.erb:3`). Semua nilai dinamis (judul, deskripsi, nama, `data-loading-text`) di-escape ERB. `importNode` di JS memakai HTML same-origin dari server sendiri, dan skrip hasil `DOMParser` tidak dieksekusi.
- Progressive enhancement: tanpa JS, "Muat lagi" tetap tautan `?page=N` biasa. Pack idempoten (`__opiniHomeBound`, `__opiniChannelBarBound`), sesuai aturan InstantClick di CLAUDE.md. Memakai `onerror: "this.remove()"`.
- A11y dasar baik: h1 `screen-reader-only`, `aria-label` pada nav/section, tabel dengan `caption`/`scope`, `aria-current`, gambar dekoratif `alt=""` + `tabindex=-1`/`aria-hidden`, `:focus-visible`. Overflow CSS ditangani (`min-width: 0`, `overflow-wrap: anywhere`, bar kanal bergulir horizontal dengan tombol Tulis tetap terlihat).
- Cakupan tes luas (request spec 473 baris, queries spec, setup spec, Jest). `opini:setup` idempoten dan "admin menang" (seed hanya untuk nilai kosong/bawaan/placeholder).

## Critical (Must Fix)
Tidak ditemukan.

- Pemeriksaan kebocoran per-user lewat fragment cache menyatakan aman untuk jalur ini. `_single_story_legacy.html.erb:103` dan jalur native `story_card_helper.rb:322` memakai `current_user.id` hanya bila `curation_view` di-pass, sedangkan `_feed.html.erb` tidak mengoper opsi itu. Tombol bookmark / `is_home_feed` juga tidak dioper (`story_card_helper.rb:162`, `_single_story_legacy.html.erb:227`). Ini bergantung pada kontrak implisit: siapa pun yang kelak menambah `curation_view:` / `is_home_feed:` ke `render_story_cards` di `_feed.html.erb` akan membocorkan data per-pengguna ke fragment bersama. Lihat I-4 (tes pengaman).

## Important (Should Fix)

**I-1. Cache `channel-tag-ids` tidak ikut di-bust oleh `opini:setup` → bar kanal & sidebar bisa kosong hingga 1 jam setelah setup pertama.**
`app/services/opini/channels.rb:27-30` memanggil `Rails.cache.fetch(..., expires_in: 1.hour)` dan menyimpan `[]` bila tag kanal belum ada. Array kosong tetap di-cache. `Setup#bust_caches` (`setup.rb`, `bust_caches`) hanya menaikkan `admin_action_taken_at` dan menghapus `navigation_links*`. Itu menginvalidasi fragment, tetapi fragment dibangun ulang dari `Opini::Channels.tags` yang masih membaca `[]` dari Rails.cache. Skenario: flag menyala (compose staging default `OPINI_HOME_ENABLED=true`), halaman dikunjungi sebelum `opini:setup`, lalu setup membuat 9 tag. Bar kanal, tabel kanal sidebar, dan `channel_for` kosong sampai TTL habis. Perbaikan: jangan cache hasil kosong (`skip_nil`-style: hapus kunci bila kosong), atau sertakan `Settings::General.admin_action_taken_at` / hitung `Tag` di kunci, atau hapus kunci di `bust_caches` (kunci memuat locale/subforem, jadi pakai `delete_matched` atau kunci versi).

**I-2. `Contact` dihapus tanpa memastikan padanan fork ada (`setup.rb` `LOCALIZED_NAV_LINKS`, `localize_nav_link`).**
`action: :delete` memanggil `link.destroy!` tanpa memeriksa bahwa tautan "Kontak Pengaduan" `/contact` sudah ada. Urutannya (`setup_navigation_links` dulu, baru `localize_default_navigation_links`) memang membuatnya ada pada alur normal. Tetapi bila `setup_pages`/nav gagal atau urutan diubah, tautan footer Contact hilang tanpa pengganti. Selain itu, `Home` → `Beranda` dan `Reading List` → `Daftar Bacaan` bisa menimpa nama yang sengaja dipertahankan admin bila admin memakai nama Inggris persis itu. Saran: untuk `:delete`, syaratkan `nav_link_exists?` pada nama padanan.

**I-3. Perilaku `opini:setup` terhadap branding admin: sebagian besar benar, ada tiga celah.**
- `placeholder?` memperlakukan `current == fallback` sebagai placeholder (`setup.rb`, `placeholder?`). Admin yang sengaja menyetel "Opini Portal" atau `#1d4ed8` akan ditimpa ENV pada run berikutnya. Dampak kecil, tetapi harus didokumentasikan.
- `setup_locale` selalu memaksa `default_locale = "id"` dan `default_content_language = "id"` pada setiap run, tanpa mengenal pilihan admin. `setup_tags` selalu menimpa `pretty_name`, `short_summary`, warna tag kanal. `upsert_nav` menimpa `icon`/`position`/`display_to`. Ketiganya berasal dari F1 (bukan diff ini), tetapi komentar header kelas ("Idempoten") dan HANDOFF menyiratkan "admin menang", padahal hanya benar untuk branding teks. Hal ini bertabrakan dengan tujuan "branding bisa diganti lewat konfigurasi": nama/warna kanal yang diedit admin hilang tiap deploy yang menjalankan task. Perlu keputusan: terapkan pola yang sama (hanya bila kosong) atau dokumentasikan secara eksplisit.
- `bust_caches` menaikkan `admin_action_taken_at` pada setiap run (tiap deploy). Efeknya semua kunci yang memakai `release_adjusted_cache_key` (seluruh situs, bukan hanya beranda) tidak valid sekaligus, sehingga ada lonjakan beban setelah deploy. Naikkan hanya bila ada perubahan yang nyata.
- Kode itu sendiri benar menjaga logo (tidak disentuh) dan tidak membocorkan rahasia. `OPINI_COMMUNITY_NAME` kosong di compose sudah benar (tidak lagi memaksa "Opini Portal").

**I-4. Tidak ada tes pengaman untuk invarian "fragment tidak memuat data per-user".**
Request spec memeriksa konten, tetapi tidak ada tes yang merender halaman sebagai dua pengguna berbeda (atau anon vs login) dan menegaskan HTML fragment feed/hero/sidebar identik di luar bagian yang sengaja berbeda. Tanpa itu, risiko di bagian Critical di atas bisa regresi diam-diam. Tambahkan tes: render sebagai user A lalu user B untuk artikel dengan `favorited_by_user_id` terisi, dan pastikan teks "picked by" tidak muncul.

**I-5. `terpopuler` memakai `ORDER BY score DESC` tanpa tiebreaker + offset-pagination (`queries.rb`, `feed_scope`; `Articles::Feeds::Timeframe` memang hanya `order(score: :desc)`).**
Skor yang sama menghasilkan urutan nondeterministik antar query. "Muat lagi" bisa menampilkan duplikat atau melewatkan artikel di batas halaman. Perbaikan: `.reorder(score: :desc, id: :desc)` pada cabang `terpopuler` dan `popular_week_ids`. Komentar "Urutan konsisten dengan feed bawaan" tidak berlaku untuk cabang ini.

**I-6. Aksesibilitas "Muat lagi" (`opiniHome.js`).**
Setelah kartu baru disisipkan, tautan yang difokuskan dihapus (`holder.replaceWith`/`remove`), sehingga fokus keyboard/screen reader jatuh ke `<body>`. Tidak ada `aria-live` atau status yang mengumumkan jumlah tulisan baru. Perbaikan: pindahkan fokus ke kartu pertama yang baru, atau tambahkan region `role="status"`. Selain itu `aria-disabled` tidak mencegah klik kedua, meski `dataset.loading` sudah menjaganya.

## Minor (Nice to Have)

- **M-1. N+1 ringan di dalam blok cache.** `opini_channel_badge` (`home_helper.rb:34-39`) memanggil `Opini::Channels.tags` (satu query `Tag` + baca cache) per kartu hero, hingga 5 kali per miss. `channel_for` memanggil `slugs` (`pluck` pada konstanta) berulang. Ambil `tags` sekali per render (memoize di `RequestStore` atau di helper). Hanya terjadi saat cache miss, tetapi gampang dirapikan.
- **M-2. Staleness bertumpuk.** Fragment (`cache ... expires_in:`) membungkus `Rails.cache.fetch` dengan TTL yang sama: feed 90+90 dtk, hero 5+5 mnt, sidebar 10+10 mnt, trending 30+30 mnt. Data bisa setua dua kali TTL, ditambah edge 60 dtk. Perlu disadari sebagai perilaku, dan sebaiknya satu lapis saja (cache ID saja, atau fragment saja).
- **M-3. `opini_cache_key` menambahkan locale secara redundan** (`release_adjusted_cache_key` sudah memuat `params[:locale]` dan subforem, tetapi tidak `I18n.locale`). Itu benar untuk kasus ini. Namun saat `release_footprint` blank, fungsi hanya mengembalikan `path`, jadi subforem hanya ada bila dioper manual. Semua pemanggil sudah mengoper subforem, tetapi lebih aman bila subforem dimasukkan di dalam `opini_cache_key` itu sendiri.
- **M-4. Overhead saat flag mati.** `Opini::Home.enabled?` dipanggil dua kali per request HTML biasa (controller `/` dan layout, `application.html.erb:177`). Itu satu pencarian Flipper tambahan di setiap halaman. Dengan flag mati tidak ada perubahan perilaku (diverifikasi lewat spec "flag off" dan baca kode), tetapi pertimbangkan memoize per-request.
- **M-5. Layout & `current_page?(root_path)`**: untuk `?filter=pilihan` pada `/`, `current_page?(root_path)` tetap benar; namun preload feed bawaan untuk user login dimatikan lewat `!@opini_home`, sedangkan halaman lain `/latest` dst. tetap bawaan. Tidak ada masalah, hanya dicatat.
- **M-6. Duplikasi konten di halaman 1:** tab `pilihan` menampilkan artikel yang sama dengan hero (hero dari `featured`). Pertimbangkan mengecualikan ID hero dari feed halaman 1 atau terima sebagai desain.
- **M-7. `active_authors` menyaring spam/suspended saat render, tetapi hasilnya di dalam fragment 10 mnt**, sehingga penulis yang baru disuspend masih tampil sampai fragment kedaluwarsa. Terima, atau bust lewat surrogate/event.
- **M-8. i18n:** kunci id/en/fr/pt sama (55 baris per berkas, struktur identik). `reading_time` dan `authors.count` di locale `id` mendefinisikan `one` dan `other` (aman). Perubahan `main/id.yml` (`create_post: Buat Tulisan` → `Tulis`) adalah perubahan global untuk setiap pemakai kunci itu, bukan hanya beranda; pastikan itu disengaja (en/fr/pt tidak diubah, jadi tidak ada ketidakselarasan, hanya inkonsistensi label antar bahasa). Kunci `feed.empty.<filter>` dibentuk dinamis dari param yang sudah di-whitelist (aman, tetapi i18n-tasks tidak bisa mendeteksi pemakaiannya; tambahkan `# i18n-tasks-use` bila alat itu dipakai).
- **M-9. Gambar hero/pick** memakai `width`/`height` tetap (1000×563, 240×135) tanpa `srcset`; ukuran tetap bisa membuat gambar besar dimuat di mobile. Pastikan CSS `max-width: 100%`/`height: auto` (ada `overflow: hidden` pada wadah; tidak saya verifikasi di browser).
- **M-10. SCSS:** `&__link { overflow: hidden; text-overflow: ellipsis }` pada link bar kanal dikombinasikan `white-space: nowrap` aman, tetapi `a { ... }` bersarang di dalamnya (baris ~66-75) tampak seperti selector tidak terpakai (link itu sendiri adalah `<a>`). Tidak saya verifikasi lewat compile CSS.
- **M-11. Tidak ada `prefers-reduced-motion`** — tidak diperlukan karena tidak ada transisi/animasi (diperiksa dengan grep).
- **M-12. Tidak ada perubahan API** (`/api/*`), jadi tidak perlu rswag. Tidak ada migrasi. Tidak ada perubahan `schema.rb`.

## Declined to judge
- Tampilan visual/responsif nyata (390px, dark theme, kontras warna kanal): perlu browser; saya hanya membaca SCSS.
- Kinerja query di tabel besar produksi (`taggings JOIN articles` 7/30 hari, `DISTINCT ON`): tidak ada `EXPLAIN`/data nyata; dibatasi cache 30 mnt.
- Hasil spec/jest/rubocop/erblint: tidak dijalankan (instruksi: read-only).
- Isi `docs/spesifikasi-modifikasi.md` dan `tmp/opini-f2-plan.md` tidak dibandingkan baris demi baris dengan implementasi; "kesesuaian dengan acceptance criteria" tidak dinilai.
- Rendering `native_render_story_cards` (Rust `forem_native`) tidak dibaca; saya hanya memeriksa sisi Ruby (`story_card_helper.rb`).
- Terjemahan fr/pt dari sisi tata bahasa/idiom (hanya membaca fr; struktur pt/en diperiksa lewat jumlah baris dan kunci).

## Assessment
**Ready to merge: With fixes** (ke `staging` dengan flag; belum untuk `main`).

Isolasi flag-off, kunci cache, dan kebersihan XSS/per-user sudah baik. Perbaiki I-1 (bar kanal bisa kosong 1 jam setelah setup), I-5 (pagination duplikat/loncat pada `terpopuler`), dan tambahkan tes pengaman I-4. Putuskan kebijakan I-3 (penimpaan tag/locale/nav tiap setup; lonjakan cache tiap run) sebelum staging dipakai admin.
