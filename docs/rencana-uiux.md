# Rencana Perbaikan UI/UX (hasil audit 9 Des 2026)

Sumber audit: "Audit UI/UX Portal Berita DikabarinAja" (7 halaman, 9 Desember 2026, benchmark Kompasiana dan Kumparan), dikirim user 9 Des 2026. Audit sendiri menyebut bahwa detail tiap temuan perlu dikonfirmasi ulang terhadap build staging terbaru dan belum ada inspeksi kode/CSS. Dokumen ini adalah hasil konfirmasi tersebut lewat pembacaan HTML staging (HTTP, tanpa browser) dan penelusuran kode di branch `staging`.

Status (10 Des 2026): UX1-UX3 sudah di-deploy ke staging; UX4 (`5ff0e76cc`), UX5 (`d15e0d5c1`), UX6 (`8d77b7573`) serta perbaikan T-01 (`bb7b017b1`) sudah di-deploy ke staging 10 Des 2026 (lihat HANDOFF). Dokumen ini awalnya perencanaan saja. Rencana kerja umum: [rencana.md](rencana.md).

Prinsip: fitur bawaan Forem, lalu konfigurasi admin (Pages, Navigation Links, Settings), lalu locale `id`, lalu CSS tema/opini, dan terakhir view/kode inti. Branding dan logo DikabarinAja yang dipasang user tidak diubah. Atribusi Forem di footer dipertahankan (kewajiban AGPL, lihat AGENTS.md butir 6).

## 1. Ringkasan audit

Lima sasaran audit: kredibilitas (hapus penanda draft/catatan internal dari halaman publik), penemuan konten, keterbacaan, konsistensi (bahasa, navigasi, label), dan kesiapan rilis (responsif, aksesibilitas, performa, alur kontributor).

Audit memuat **7 temuan** di bagian 02 (2 P0, 3 P1, 2 P2) dan **backlog 8 butir** UX-01 sampai UX-08 di bagian 06:

| Prioritas audit | Jumlah temuan (bag. 02) | Padanan tingkat di dokumen ini | Butir backlog |
| :--- | :--- | :--- | :--- |
| P0 | 2 | kritis | UX-01, UX-02 |
| P1 | 3 | tinggi | UX-03, UX-04, UX-05, UX-06 |
| P2 | 2 | sedang | UX-07 |
| P3 | 0 | rendah | UX-08 |

Bagian 03 sampai 05 audit berisi arah desain (urutan modul beranda, pengalaman baca artikel, design system, pengalaman kontributor, roadmap sprint, checklist QA), bukan temuan baru. Butir-butir itu dipakai sebagai kriteria fase dan sumber "usulan tambahan" (bagian 4).

## 2. Hasil verifikasi terhadap staging (9 Des 2026, sekitar 23.00 WIB)

| ID | Temuan audit | Status verifikasi | Bukti di staging |
| :--- | :--- | :--- | :--- |
| UX-01 | Konten publik memuat label DRAFT atau catatan internal | **Terjadi** | Banner "DRAFT - menunggu review pemilik portal. Bukan teks hukum final." tampil di 8 halaman: `/about`, `/code-of-conduct`, `/terms`, `/privacy`, `/contact`, `/kriteria-kurasi`, `/program-topik`, `/lencana-penulis-terpercaya`. Satu artikel terbit (`/seha/penguatan-layanan-primer-hingga-imunisasi-heksavalen-arah-kesehatan-indonesia-akhir-2026-16g9`, artikel sorotan beranda) memuat bagian "Catatan Sebelum Menekan Terbitkan" berisi instruksi penulisan ("Gunakan 4 tag tanpa spasi ... agar tidak memicu pesan error validasi"). |
| UX-02 | Label "Fakta" tidak selaras status verifikasi sumber | **Terjadi** | Artikel Huang "Kebangkitan AI China ..." berlabel **Fakta** di kicker, tetapi blok Sumber di bawah isi berbunyi "Klaim dalam tulisan ini belum terverifikasi". Label di atas dan peringatan di bawah saling bertentangan. |
| UX-03 | Kategori kosong, tab belum terisi, tautan kanal tidak konsisten | **Terjadi** | 4 dari 9 kanal kosong (Opini, Nasional & Publik, Budaya & Gaya Hidup, Kisah & Perjalanan): daftar `#substories` kosong tanpa pesan, sidebar tetap menampilkan "Tulisan #opini yang lebih lama 1". Tab **Pilihan** beranda: "Belum ada tulisan pilihan." Footer memuat dua tautan ke `/t/hiburan` dengan label berbeda: "Hiburan & Komunitas" dan "Hiburan & Sport". |
| UX-04 | Header dan homepage (hierarki, duplikasi modul) | **Duplikasi terjadi**; responsivitas belum diuji visual | Artikel sorotan "Penguatan Layanan Primer ..." juga menjadi kartu pertama tab Terbaru dan nomor 1 "Terpopuler Pekan Ini". Artikel pendamping hero juga muncul di "Terpopuler Pekan Ini" dan widget Penulis Aktif. Label hero "Sorotan Pekan Ini" adalah fallback karena belum ada Pilihan/Artikel Utama. Baris kanal sudah bisa digeser horizontal di mobile (CSS `_home.scss`). |
| UX-05 | Template artikel dan metadata | **Sebagian sudah sesuai spec** | Lebar baca 45rem (720px), body 18px, line-height 1,75 (sesuai rentang audit 680-760px, 17-19px, 1,6-1,8). Masalah: tanggal "9 Dec" dan "Diedit pada 6 Dec" (nama bulan Inggris); ringkasan/dek tidak tampil di bawah judul; bagikan muncul tiga kali (menu kiri bawaan X/LinkedIn/Facebook/Mastodon, blok WhatsApp di header, blok WhatsApp di footer artikel); tombol "Dorong" (boost bawaan) tampil untuk semua pengunjung. |
| UX-06 | Footer, microcopy, identitas brand | **Terjadi** | Footer: "Dibangun di atas Forem ... DEV ... Ruby on Rails" (atribusi wajib AGPL, hanya boleh diperkecil). `/faq` menampilkan placeholder Inggris "The production FAQ page is a page generated at /admin/customization/pages ! This one is just a placeholder." Halaman masuk: judul tab "Welcome!", label "Password", "Remember me". Sidebar kanal "Kanal & Topik Aktif" memakai singkatan "7h"/"30h". Tautan di bawah komentar "Kode Etik" menuju halaman yang di footer bernama "Pedoman Komunitas & Komentar". Halaman Laporkan Pelanggaran: tombol "Kirim Masukan". |
| UX-07 | Profil kontributor minim konteks jika bio kosong | **Terjadi sebagian** | Kotak penulis di akhir artikel dan tab Tentang Penulis menampilkan fallback "Penulis belum menambahkan bio." Header profil tidak menampilkan bio bila kosong (tanpa fallback). Tidak ada ajakan bagi pemilik profil untuk melengkapi bio. |
| UX-08 | Usability test dan audit CWV/a11y | Belum dilakukan (sesuai catatan audit) | Tidak diukur. Temuan teknis terkait: sebagian URL gambar (logo, cover, avatar, `og:image`) memakai `http://` pada halaman HTTPS dan dialihkan 307 ke HTTPS. |

## 3. Tabel temuan: penyebab, lokasi, pendekatan, effort

Effort: S = kecil (kurang dari setengah hari), M = sedang (1-2 hari), L = besar (lebih dari 2 hari). Pendekatan mengikuti urutan preferensi di AGENTS.md.

| ID | Tingkat | Area | Penyebab / lokasi | Pendekatan perbaikan | Effort |
| :--- | :--- | :--- | :--- | :--- | :--- |
| UX-01a | kritis | Halaman tata kelola dan bantuan | `Opini::Setup::DRAFT_BANNER` (`app/services/opini/setup.rb` baris 8) ditambahkan ke isi setiap Page yang dikelola setup (`page_body`, baris 460). Menjalankan `opini:setup` lagi akan memasang ulang banner. | Konten/admin: setelah teks final disetujui pemilik portal, hapus banner dari isi Page lewat Admin > Customization > Pages. Kode kecil: ubah setup agar banner tidak dipasang ulang (opsi ENV/flag, atau hapus konstanta), supaya idempoten. | S (kode) + konten pemilik |
| UX-01b | kritis | Isi artikel | Catatan proses penulisan ikut tersimpan di badan artikel (kemungkinan sisa dari alat bantu menulis). Bukan bug tampilan. | Konten: editor menghapus bagian itu dari artikel (butuh persetujuan user/penulis). Pencegahan: checklist kurasi F7/F8 menambah butir "tidak ada catatan internal/instruksi penulisan di badan tulisan"; opsional peringatan lunak di editor bila ada heading seperti "Catatan Sebelum Menekan". | S (konten), M (peringatan editor, opsional) |
| UX-02 | kritis | Label jenis tulisan (F12) | `app/helpers/opini/article_kinds_helper.rb#opini_kind_label` menampilkan label jenis apa adanya. Peringatan hanya di blok Sumber bawah (`app/views/opini/articles/_kind_details.html.erb`). Label kartu/kicker: `app/views/opini/articles/_card.html.erb`, `app/views/opini/articles/_kicker.html.erb`, `app/views/opini/home/_hero_pick.html.erb`, `app/views/articles/show.html.erb`. Locale `config/locales/opini/kinds.id.yml`. | Locale + view kecil: untuk Fakta dengan `opini_unverified`, tampilkan penanda di samping label (mis. "Fakta · Belum terverifikasi") atau pindahkan peringatan ke atas judul; alternatif kebijakan: ubah nama label publik atau larang opsi "Belum terverifikasi". Pilihan mengubah produk, lihat pertanyaan Q3. | S-M |
| UX-03a | tinggi | Halaman kanal kosong | View bawaan `app/views/stories/tagged_articles/index.html.erb` dan feed async; tidak ada empty state. Sidebar tag bawaan menampilkan "Tulisan #tag yang lebih lama" + nomor halaman walau kosong. Locale `config/locales/views/tags/id.yml` (sidebar `guidelines: panduan pengiriman tulisan` huruf kecil). | View/JS kecil + locale: empty state ramah ("Belum ada tulisan di kanal ini") + ajakan "Tulis di kanal ini" (`/new/<kanal>`) + rekomendasi kanal lain yang berisi. Sembunyikan blok "lebih lama" bila kosong. Kapitalisasi "Panduan pengiriman tulisan". | M |
| UX-03b | tinggi | Tab Pilihan beranda | Belum ada artikel `featured`; empty state sudah ada. | Admin/operasional: kurator menandai Pilihan (atau Artikel Utama F8). UI: bila tab kosong, sembunyikan tab atau ganti pesan dengan ajakan yang lebih berguna. Tergantung keputusan Q6. | S |
| UX-03c | tinggi | Footer, duplikat kanal | Data Navigation Links di DB staging: ada entri tambahan "Hiburan & Sport" ke `/t/hiburan` selain entri setup "Hiburan & Komunitas". `Opini::Setup` hanya upsert entri kanonik, tidak menghapus entri lain. Footer `app/views/layouts/_footer.html.erb`. | Admin config: hapus/ubah Navigation Link "Hiburan & Sport" (Admin > Customization > Navigation). Opsional kode kecil: `opini:setup` melaporkan tautan kanal ganda di status. | S |
| UX-04a | tinggi | Beranda, duplikasi modul | `Opini::Home::Queries` (`app/services/opini/home/queries.rb`): `hero_ids`, `feed_ids`, `popular_week_ids`, top rated, penulis aktif dihitung terpisah tanpa daftar ID yang sudah tampil. | Kode opini (bukan inti Forem): deduplikasi berurutan di beranda halaman 1: feed mengecualikan ID hero (dan Diangkat/Topik bila tampil); sidebar "Terpopuler Pekan Ini" mengecualikan hero. Hati-hati cache: hasil tetap daftar ID, dedup dilakukan setelah ambil dari cache, dan jumlah item feed dijaga (ambil cadangan). | M |
| UX-04b | sedang | Beranda, hierarki modul | Urutan saat ini: Topik Tren, Hero (1 utama + 4 pendamping), Diangkat Kembali, Topik Pilihan, feed bertab + sidebar. Audit mengusulkan: header, topik hangat, hero + 2 pendamping, terbaru + terpopuler, pilihan editor, ajakan bergabung + footer. | Desain/CSS: jumlah pendamping hero, penamaan label hero fallback. Perubahan struktur hanya setelah wireframe disetujui (Q7). | S (label) / M-L (struktur) |
| UX-05a | tinggi | Tanggal berbahasa Inggris | Locale `id` tidak punya `date.month_names`/`abbr_month_names`, juga tidak punya `datetime.distance_in_words` (hanya `distance_in_words_ago`). Fallback `config.i18n.fallbacks = [:en]`. Format `%b` di `views.opini.card.date_format` dan `joined_format` (`config/locales/views/opini/id.yml`), `local_date` (`app/helpers/date_helper.rb`, inti). Kartu: `app/helpers/opini/card_helper.rb#opini_card_time` memanggil `time_ago_in_words` tanpa scope lalu menambah "lalu". | Locale saja: tambah nama bulan Indonesia di `config/locales/id.yml` (`date` dan `time`) dan salin kunci `datetime.distance_in_words_ago` ke `datetime.distance_in_words`. Tidak menyentuh kode inti. | S |
| UX-05b | sedang | Halaman baca, dek/ringkasan | Field `description` (lead) ada di editor F4 tetapi hanya dipakai untuk meta/OG, tidak dirender di halaman baca. | View kecil di `app/views/articles/show.html.erb` (inti, titik sudah disentuh F3) atau partial opini: tampilkan dek di bawah judul bila ada. | S |
| UX-05c | sedang | Halaman baca, bagikan dan aksi | Tiga area bagikan: menu kiri bawaan (`app/views/articles/_actions.html.erb`, `_multiple_reactions.html.erb`) dan dua blok opini `app/views/opini/articles/_share.html.erb` (header dan footer). Tombol boost "Dorong" bawaan selalu dirender. | CSS/view: satukan bagikan (WhatsApp + salin tautan + lainnya dalam satu tempat), sembunyikan duplikat; "Dorong" diganti label jelas atau disembunyikan untuk non-penulis (Q9). | S-M |
| UX-06a | tinggi | Footer, atribusi Forem | `app/views/layouts/_footer.html.erb` baris 33-40 (inti, komentar kode menyatakan wajib untuk AGPL). | CSS tema: perkecil ukuran/kontras teks atribusi, jangan hapus tautan. Tidak diubah isinya tanpa tinjauan lisensi. | S |
| UX-06b | sedang | `/faq` placeholder Inggris | Route `/faq` bawaan (`config/routes.rb`) merender `app/views/pages/faq.en.html.erb` (placeholder). Tidak ada varian `id`, tidak ditautkan dari footer staging. | Admin config: buat Page `faq` lewat Admin > Customization > Pages (Page menimpa template) atau tambah template `faq.id.html.erb`. Atau biarkan bila memang tidak dipakai. | S |
| UX-06c | sedang | Halaman masuk/daftar | Judul hardcode `<% title "Welcome!" %>` di `app/views/devise/registrations/new.html.erb`; "Confirm your email" di `app/views/devise/confirmations/new.html.erb`; "Set your Password to Join" di invitations. Label "Password" dan "Remember me" berasal dari `f.label` bawaan (`app/views/shared/authentication/_email_login_form.html.erb`); locale `id` tidak punya terjemahan nama atribut (`activerecord.attributes.user.password` / `remember_me`, dan `helpers.label`), jadi jatuh ke bahasa Inggris. Tagline "adalah komunitas dari penulis yang luar biasa" dari locale `config/locales/views/auth/id.yml`. | Locale untuk label atribut (`activerecord.attributes.user` / `helpers.label` di locale `id`); view inti kecil untuk judul halaman (`title t(...)`). Catat perubahan inti di HANDOFF. | S |
| UX-06d | rendah | Sidebar kanal, singkatan | `config/locales/views/opini/id.yml` `week_short: "7h"`, `month_short: "30h"`; `app/views/opini/home/_sidebar_channels.html.erb` (teks lengkap ada untuk pembaca layar dan tooltip). | Locale: ganti "7h"/"30h" menjadi "7 hr"/"30 hr" atau "7 hari"/"30 hari" bila muat. | S |
| UX-06e | rendah | Penamaan pedoman | "Kode Etik" (`config/locales/views/articles/id.yml`, `comments/id.yml`) vs judul halaman "Pedoman Komunitas & Komentar". | Locale: samakan menjadi "Pedoman Komunitas" atau sesuai keputusan Q10. | S |
| UX-07 | sedang | Profil penulis | `app/views/opini/profile/_header.html.erb` hanya merender bio bila ada. Fallback ada di `app/views/opini/profile/_about.html.erb` dan `app/views/opini/articles/_author_box.html.erb`. | View opini: fallback netral untuk pengunjung; untuk pemilik profil tampilkan ajakan "Lengkapi bio Anda" ke `/settings/profile`. | S |
| UX-08 | rendah | QA rilis | Belum ada pengukuran CWV, a11y, responsif, usability. | QA: Lighthouse/PageSpeed (mobile+desktop), axe/WAVE, cek lebar 360/390/768/1280, navigasi keyboard, kontras, focus state. Perbaikan menyusul dari hasil. | M |

Catatan tambahan hasil verifikasi (masuk usulan tambahan): URL gambar `http://` di halaman HTTPS (logo di header, cover, avatar, `og:image` artikel Seha). HTTP dialihkan 307 ke HTTPS, jadi gambar tetap tampil, tetapi boros satu redirect dan `og:image` http kurang ideal untuk pratinjau berbagi. Kemungkinan berasal dari ENV `APP_PROTOCOL` default `http://` (`config/environments/production.rb`) atau URL tersimpan; perlu dicek di ENV Coolify tanpa mencetak secret.

## 4. Usulan tambahan (di luar temuan audit)

Ditandai jelas sebagai usulan dari Opini Dev, bukan temuan audit.

| ID | Usulan | Alasan | Pendekatan | Effort |
| :--- | :--- | :--- | :--- | :--- |
| T-01 | Seragamkan URL gambar ke HTTPS | Logo, cover, avatar, dan `og:image` sebagian `http://` | Cek ENV `APP_PROTOCOL` staging; bila `https://`, periksa URL tersimpan. Jangan ganti logo. | S |
| T-02 | Tautkan halaman bantuan program dari footer/Tentang | `/kriteria-kurasi`, `/program-topik`, `/lencana-penulis-terpercaya` tidak ditautkan dari beranda/footer; pembaca tidak menemukan penjelasan label Pilihan/Artikel Utama | Admin Navigation Links (section other) setelah teks tidak DRAFT lagi | S |
| T-03 | Tampilkan ringkasan/dek di bawah judul artikel | Hierarki baca ala media; dek sudah diisi penulis | Lihat UX-05b | S |
| T-04 | Penanda "Diperbarui" yang jelas dan konsisten | Audit minta informasi pembaruan; saat ini "Diedit pada 6 Dec" | Locale tanggal (UX-05a) + gaya kecil | S |
| T-05 | Breadcrumb kanal di halaman artikel (Beranda > Kanal > Judul) | Orientasi dan SEO | Kicker kanal sudah berupa tautan; tambah schema BreadcrumbList opsional | S-M |
| T-06 | Sembunyikan kanal kosong dari "Kanal & Topik Aktif" atau beri status "Segera" | Sidebar menampilkan 4 kanal bernilai 0 di bawah judul "Aktif" | View opini `app/views/opini/home/_sidebar_channels.html.erb` | S |
| T-07 | Kartu artikel editorial untuk halaman kanal `/t/<kanal>` dan `/latest`, `/top/week` | Halaman kanal masih memakai kartu feed forum bawaan (kata "reaksi", tata letak forum), tidak konsisten dengan kartu beranda | View/CSS; lebih berisiko merge, perlu keputusan Q8 | M-L |
| T-08 | Kamus microcopy Indonesia | Audit minta standarisasi bahasa | Dokumen `docs/microcopy-id.md`: istilah baku (tulisan, nilai, kanal, pedoman, masuk, daftar) | S |
| T-09 | Pesan error username lebih jelas | Dari laporan user sebelumnya: "Username tidak valid" untuk "elon m" | Locale validasi | S |
| T-10 | Token desain terdokumentasi | Audit minta design tokens (warna, tipografi, spasi, kartu) | Dokumentasikan token yang sudah ada (`--opini-*` di `app/assets/stylesheets/opini/*.scss`) tanpa mengganti warna brand | S |
| T-11 | Indikator progres baca / daftar isi untuk artikel panjang | Kenyamanan membaca esai panjang | JS kecil opini; opsional | M |

## 5. Rencana fase

Urutan berdasarkan dampak (kredibilitas dulu) dan ketergantungan (keputusan konten pemilik portal, locale sebelum metadata artikel). Setiap fase dikerjakan di `staging` oleh CLI worker, dites, lalu deploy staging hanya setelah user setuju.

### UX1 - Kredibilitas konten publik (kritis)
- **Cakupan:** UX-01a, UX-01b, UX-02.
- **Berkas:** `app/services/opini/setup.rb` (banner draft), `app/services/opini/page_content.rb`; `app/helpers/opini/article_kinds_helper.rb`, `app/views/opini/articles/_kind_details.html.erb`, `config/locales/opini/kinds.id.yml`; konten Pages dan artikel di DB staging.
- **Ketergantungan:** keputusan Q1 (banner DRAFT), Q2 (catatan internal di artikel), Q3 (aturan label Fakta).
- **Kriteria penerimaan:** tidak ada teks "DRAFT", "placeholder", atau catatan internal/instruksi penulisan di halaman publik; label Fakta dan status sumber tidak bertentangan di satu halaman.
- **Verifikasi:** `curl --resolve` ke 8 halaman + artikel sorotan, `grep -i "draft\|placeholder\|catatan sebelum"` pada teks terlihat = 0; RSpec `spec/services/opini/setup_spec.rb` (setup tidak memasang ulang banner), `spec/requests/opini/article_kinds_spec.rb` (label + peringatan).

### UX2 - Bahasa, footer, dan identitas (tinggi/sedang)
- **Cakupan:** UX-05a, UX-06a, UX-06b, UX-06c, UX-06d, UX-06e, T-08, T-09.
- **Berkas:** `config/locales/id.yml`, `config/locales/views/opini/id.yml`, `config/locales/views/tags/id.yml`, `config/locales/views/auth/id.yml`, `config/locales/views/articles/id.yml`, `config/locales/views/comments/id.yml`, `app/views/devise/registrations/new.html.erb`, `app/views/devise/confirmations/new.html.erb`, `app/views/layouts/_footer.html.erb` (hanya CSS).
- **Kriteria penerimaan:** semua tanggal tampil dengan bulan Indonesia (Des, Nov, ...); waktu relatif "2 jam lalu" tanpa kata Inggris; halaman masuk tanpa "Welcome!", "Password", "Remember me"; `/faq` tidak menampilkan placeholder Inggris; atribusi Forem tetap ada dan tertaut.
- **Verifikasi:** RSpec helper `spec/helpers/opini/card_helper_spec.rb` (label waktu id), `spec/i18n_spec.rb`; HTTP `grep` pada HTML staging untuk " Dec ", "about ", "lalu lalu", "Welcome!", "Remember me", "placeholder".

### UX3 - Beranda dan kanal: penemuan konten (tinggi)
- **Cakupan:** UX-03a, UX-03b, UX-03c, UX-04a, UX-04b (label), T-02, T-06.
- **Berkas:** `app/services/opini/home/queries.rb`, `app/views/opini/home/*`, `app/views/stories/tagged_articles/index.html.erb` (inti, catat di HANDOFF), locale terkait; data Navigation Links (admin).
- **Ketergantungan:** Q5 (kanal kosong), Q6 (tab Pilihan kosong), Q7 (wireframe).
- **Kriteria penerimaan:** artikel yang tampil di hero tidak muncul lagi di feed halaman 1 dan sidebar Terpopuler; kanal kosong menampilkan pesan ramah + ajakan menulis; footer tanpa kanal ganda; tidak ada regresi cache (beranda tetap tanpa data per pengguna).
- **Verifikasi:** RSpec `spec/requests/opini/home_spec.rb`, `spec/services/opini/home`; HTTP: kumpulkan `href` artikel per modul beranda dan pastikan tidak beririsan; `/t/opini` memuat empty state; hitung tautan `/t/hiburan` di footer = 1.

### UX4 - Halaman baca artikel (tinggi/sedang)
- **Cakupan:** UX-05b, UX-05c, T-03, T-04, T-05.
- **Berkas:** `app/views/articles/show.html.erb` (inti, sudah disentuh F3/F12), `app/views/opini/articles/_share.html.erb`, `_footer.html.erb`, `app/views/articles/_multiple_reactions.html.erb`, `app/assets/stylesheets/opini/_article.scss`.
- **Ketergantungan:** UX2 (tanggal Indonesia); Q9 (tombol Dorong).
- **Kriteria penerimaan:** dek tampil bila ada; satu area bagikan yang jelas (WhatsApp + salin tautan + lainnya); lebar baca dan tipografi tetap sesuai spec (720px, 18px, 1,75); tidak ada elemen fixed yang menutupi teks di mobile.
- **Verifikasi:** RSpec `spec/requests/opini/article_spec.rb`; HTTP hitung blok `opini-share` dan menu bagikan; cek visual 390px dan 1280px oleh user atau browser.

### UX5 - Profil dan alur kontributor (sedang)
- **Cakupan:** UX-07, bagian audit "alur menulis" (autosave, pratinjau, status, panduan sumber).
- **Berkas:** `app/views/opini/profile/_header.html.erb`, `app/views/opini/articles/_author_box.html.erb`, locale profil; editor `app/javascript/article-form/opini/*` bila ada penyesuaian panduan sumber.
- **Kriteria penerimaan:** profil tanpa bio menampilkan fallback netral untuk pengunjung dan ajakan melengkapi untuk pemilik; editor tetap menampilkan panduan jenis tulisan/sumber F12.
- **Verifikasi:** RSpec `spec/requests/opini/profile_spec.rb`; HTTP `/seha` (tanpa bio) dan `/elon` (ada bio).

### UX6 - Kesiapan rilis: aksesibilitas, performa, SEO teknis (rendah, berkelanjutan)
- **Cakupan:** UX-08, T-01, T-10.
- **Kriteria penerimaan:** WCAG 2.2 AA untuk temuan kritis; target CWV p75 LCP <= 2,5 dtk, INP <= 200 ms, CLS <= 0,1 (target, belum diukur); URL gambar HTTPS; checklist QA audit bagian 05 tercentang.
- **Verifikasi:** Lighthouse/PageSpeed, axe; HTTP `grep 'http://opini-staging'` = 0 pada HTML.

## 6. Pertanyaan dan hal yang perlu keputusan user

1. **Q1 Banner DRAFT (UX-01a):** apakah teks 8 halaman tata kelola/bantuan sudah final sehingga banner boleh dihapus? Atau banner disembunyikan dulu walau teks belum final? Siapa yang menyunting isi final?
2. **Q2 Catatan internal di artikel (UX-01b):** bagian "Catatan Sebelum Menekan Terbitkan" di artikel sorotan "Penguatan Layanan Primer ..." boleh dihapus oleh tim? Ini isi tulisan penulis, jadi perlu persetujuan.
3. **Q3 Aturan label Fakta (UX-02):** pilih salah satu: (a) label menjadi "Fakta · Belum terverifikasi" saat penulis memilih opsi itu; (b) peringatan dipindah ke atas judul; (c) hapus opsi "Belum terverifikasi" sehingga Fakta wajib bersumber; (d) ganti nama label publik "Fakta". Ini mengubah makna produk F12.
4. **Q4 Atribusi Forem di footer (UX-06a):** setuju hanya diperkecil (tidak dihapus) karena kewajiban AGPL?
5. **Q5 Kanal kosong (UX-03a):** tampilkan empty state + ajakan menulis, atau sembunyikan kanal kosong dari navigasi? Spesifikasi menetapkan 9 kanal resmi di navigasi, jadi usulan default: tetap tampil + empty state.
6. **Q6 Tab Pilihan kosong (UX-03b):** sembunyikan tab sampai ada Pilihan, atau kurator menandai Pilihan/Artikel Utama sekarang?
7. **Q7 Arah desain (UX-04b, design system audit):** apakah perlu desain ulang visual (navy/koral, font Inter/Plus Jakarta Sans, hero + 2 pendamping)? Saat ini judul memakai serif Georgia dan warna mengikuti Settings admin. Usulan default: tidak mengganti identitas visual tanpa persetujuan; hanya rapikan hierarki dan duplikasi.
8. **Q8 Halaman kanal (T-07):** apakah halaman `/t/<kanal>` perlu memakai kartu editorial seperti beranda? Menyentuh view inti dan menambah risiko merge.
9. **Q9 Tombol "Dorong" (UX-05c):** ganti label (mis. "Promosikan"), sembunyikan untuk pembaca, atau biarkan?
10. **Q10 Nama pedoman (UX-06e):** "Kode Etik" atau "Pedoman Komunitas & Komentar" sebagai istilah tunggal?
11. **Q11 Duplikat footer "Hiburan & Sport" (UX-03c):** hapus entri Navigation Link itu? Apakah label "Hiburan & Sport" memang diinginkan sebagai nama kanal?
12. **Q12 Urutan fase:** setuju UX1 sampai UX6 seperti di atas? Fase mana yang boleh langsung dikerjakan?

## 6a. Keputusan user (dikonfirmasi 9 Des 2026, malam WIB)

User menyetujui semua usulan default dan meminta fase UX1, UX2, UX3 dikerjakan sekarang. Ringkas:

1. Banner DRAFT dihapus dari 8 halaman bantuan/tata kelola (teks sudah final). (Q1)
2. Bagian "Catatan Sebelum Menekan Terbitkan" dihapus dari artikel sorotan Seha ("Penguatan Layanan Primer..."). Hanya bagian itu, isi lain tidak diubah. (Q2)
3. Fakta dengan sumber belum terverifikasi: label menjadi "Fakta · Belum terverifikasi", sejalan dengan blok Sumber. (Q3)
4. Atribusi Forem di footer dipertahankan, hanya diperkecil (AGPL). (Q4)
5. Kanal kosong tetap di navigasi, tampil empty state dengan ajakan menulis. (Q5)
6. Tab Pilihan disembunyikan selama belum ada artikel Pilihan. (Q6)
7. Identitas visual (warna, logo, font) tidak berubah; branding/logo DikabarinAja tidak boleh ditimpa. (Q7)
8. Label tombol "Dorong" menjadi "Dukung tulisan ini" (hanya bila perubahan locale sepele; bila tidak, ditunda ke UX4). (Q9)
9. Istilah tunggal: "Pedoman Komunitas". (Q10)
10. Tautan footer ganda "Hiburan & Sport" dihapus; "Hiburan & Komunitas" dipertahankan. (Q11)

Aturan data: perubahan yang menyentuh isi database staging (banner di Pages, bagian di artikel Seha, tautan navigasi) diimplementasikan sebagai rake task idempoten `opini:uiux:apply` dengan mode dry-run, dijalankan setelah deploy atas persetujuan user. Perubahan yang berada di kode dikerjakan di kode.

## 7. Di luar lingkup dokumen ini

Menulis atau menerbitkan konten, media sosial, perubahan DNS, deploy produksi, dan perubahan branding/logo.

## 8. Status pelaksanaan UX4-UX6 (10 Des 2026)

- **UX4** `5ff0e76cc`: dek di bawah judul (disembunyikan bila hanya potongan otomatis body), satu area bagikan `#bagikan` di footer artikel + tautan "Bagikan" di header, "Diperbarui <tanggal>" (> 1 jam setelah terbit), breadcrumb + JSON-LD BreadcrumbList, **T-07 diimplementasikan**: kanal resmi `/t/<kanal>` memakai kartu editorial (flag `opini_home`), infinite scroll JS dimatikan di sana, tombol "Lihat tulisan lainnya". Sentuhan inti: 4 berkas (dicatat di HANDOFF).
- **UX5** `d15e0d5c1`: UX-07 fallback bio + ajakan "Lengkapi bio Anda" khusus pemilik (dirender tersembunyi, diaktifkan JS karena halaman di-cache edge), terjemahan devise (konfirmasi, undangan, sandi, mailer), "Bergabung" di kartu pratinjau, subjek/isi surel review memakai locale situs (penyebab bahasa Inggris: job Sidekiq berlocale `:en`), pesan username akurat, langkah data `rename_pedoman_heading`.
- **UX6** `8d77b7573`: UX-08 a11y/performa, **T-01 = data tersimpan `http://`** (ENV sudah https) lewat langkah `https_asset_urls` dan `logo_aspect_ratio`, T-10 `docs/design-tokens.md`, `docs/qa-rilis.md` (skor before; kolom after diisi setelah deploy).
- **Belum:** UX-08 usability test dengan pengguna nyata, T-09 sudah (pesan username), T-11 (progres baca) tidak dikerjakan.
- **Urutan deploy:** deploy staging, `opini:uiux:apply[dry_run]`, `opini:uiux:apply` (dua kali; kedua "tidak ada perubahan"), `opini:uiux:status`, lalu Lighthouse "after".

## 9. Review UI/UX tambahan (Seha, 10 Des 2026): Sprint 1 dan Sprint 2

Sumber: review UI/UX staging yang dikirim user (dilihat sebagai admin). Tiap butir diverifikasi terhadap staging terkini (deploy `bb7b017b1`) sebelum dikerjakan.

### 9a. Sprint 1 (bug P0 dan bahasa), selesai, belum di-deploy
Commit `25c3c72a0` (1A), `693d1fab7`, `08ced34b9`, `c33e44238` (1B). Rincian per butir di HANDOFF "Sprint 1A" dan "Sprint 1B".
- Terbaru hanya 1 tulisan: akar masalah `Articles::Feeds::Latest` memakai `score > N`; ambang 0 menyaring semua tulisan score 0. Kini ambang admin bermakna `>=`.
- Footer di beranda: aturan inti `.stories-index + #footer { display: none }` ditimpa dari CSS opini.
- Satu tombol Tulis (header); tab Terbaru/Terpopuler tanpa muat ulang; statistik kartu berupa teks; Topik Tren satu; judul hero tidak dipotong; alt gambar terisi; teks Inggris hardcode diterjemahkan; sisa a11y Lighthouse; panel moderasi tanpa navigasi situs.
- Sudah benar saat diverifikasi: placeholder "Cari..." dan "Temukan tulisan terkait..." (anonim).

### 9b. Keputusan user untuk Sprint 2 (10 Des 2026)
1. **Fokus produk: pembaca, konten dominan (gaya Kumparan).** Tombol "Tulis" hanya di header dan lebih tidak mencolok; blok CTA menulis di badan beranda dihapus (CTA tetap di empty state).
2. **Halaman artikel:** judul, penulis, dan tanggal DI ATAS gambar sampul.
3. **Tipografi isi artikel:** 18 px, line-height 1,7, SATU web font self-hosted (tanpa CDN Google Fonts), `font-display: swap`, lisensi terbuka. Dipilih **Source Serif 4** (variabel, SIL OFL 1.1): berkas variabel 51 KB mencakup bobot 400-700, cakupan Latin lengkap untuk bahasa Indonesia, nyaman untuk teks panjang 18 px. Identitas visual dan warna logo tidak berubah.
4. **Rel reaksi:** jantung diganti kategori "nilai" ala Kompasiana: **Aktual, Inspiratif, Bermanfaat, Menarik, Unik** (dipetakan ke lima slug reaksi Forem yang sudah ada, tanpa migrasi data); istilah dan ikon seragam di rel, kartu, dan bilah mobile.
5. **Label Fakta:** sumber TIDAK wajib; editor hanya menampilkan saran bila jenis = Fakta dan belum ada tautan sumber.
6. **Kanal:** 6 kanal utama + dropdown "Lainnya", dapat dikonfigurasi (bukan hardcode). Enam utama menurut urutan prioritas spesifikasi: Opini, Nasional & Publik, Ekonomi & Bisnis, Teknologi & Digital, Humaniora & Sosial, Budaya & Gaya Hidup. Lainnya: Kesehatan & Wellness, Kisah & Perjalanan, Hiburan & Komunitas. Kanal kosong tetap ada di navigasi (keputusan sebelumnya).
7. **Beranda:** widget peringkat (Terpopuler Pekan Ini, Nilai Tertinggi, Kanal & Topik Aktif, Penulis Aktif) disembunyikan sampai jumlah tulisan terbit mencapai ambang yang dapat dikonfigurasi (default 30); angka statistik "7 hr / 30 hr" dihapus dari tampilan pembaca.
8. **Kartu:** satu pola meta di semua kartu (penulis, lencana terverifikasi, kanal, tanggal relatif) dan label Fakta/Fiksi di posisi yang sama pada setiap kartu dengan tooltip/tautan penjelasan.
9. **Kartu penulis:** tidak muncul tiga kali: pertahankan byline dan "Tentang penulis" di akhir artikel; kartu penulis di sidebar dihapus.
10. **Sidebar kanan artikel:** dihapus agar konten terpusat (fokus pembaca); tulisan terkait tetap di bawah artikel.
11. **Kedalaman perubahan:** UI diubah seperlunya; utamakan tema/CSS/i18n/partial opini/feature flag; sentuhan inti minimal dan tercatat di HANDOFF.

### 9c. Status pelaksanaan Sprint 2 (10 Des 2026), selesai di kode, belum di-deploy
- Sprint 2A `4ac2ac1ec`: judul/dek/byline di atas sampul; Source Serif 4 self-hosted (18 px, line-height 1,7, `font-display: swap`); sidebar kanan artikel dihapus (konten terpusat), kartu penulis hanya byline + "Tentang penulis"; Tulis di header bergaya sekunder.
- Sprint 2B `1a6227958`: lima kategori nilai **Aktual, Inspiratif, Bermanfaat, Menarik, Unik** (pemetaan: fire=Aktual, unicorn=Inspiratif, like=Bermanfaat, raised_hands=Menarik, exploding_head=Unik) menggantikan jantung; seragam di rel, kartu, bilah mobile, notifikasi.
- Sprint 2C `aeab57533`: partial bersama `_card_meta.html.erb` (label jenis, penulis, lencana, kanal, tanggal relatif, "N nilai · M komentar"); "Apa ini?" membuka penjelasan + tautan `/kriteria-kurasi`; sumber Fakta tidak wajib, editor menampilkan saran.
- Sprint 2D: 6 kanal utama (Opini, Nasional & Publik, Ekonomi & Bisnis, Teknologi & Digital, Humaniora & Sosial, Budaya & Gaya Hidup) + "Lainnya" (Kesehatan & Wellness, Kisah & Perjalanan, Hiburan & Komunitas), dikonfigurasi lewat `Settings::Opini` dan rake `opini:config:status`/`opini:config:set`; widget peringkat tampil mulai **30** tulisan terbit; angka 7/30 hari dan jumlah tulisan penulis dihapus; CTA menulis di badan beranda dihapus.
