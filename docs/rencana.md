# Rencana Kerja Opini Portal

Acuan: [`docs/spesifikasi-modifikasi.md`](spesifikasi-modifikasi.md). Prinsip: bawaan Forem → konfigurasi admin/Liquid/i18n `id` → kode inti sebagai pilihan terakhir (lihat `AGENTS.md`).
Kerja di branch `staging`; `main` hanya via PR.

## Keputusan
Dicatat 6 Des 2026 (keputusan user):
1. **Nama & domain**: belum ada. Pakai nama sementara **"Opini Portal"**. Branding wajib mudah diganti lewat konfigurasi (Settings admin / ENV), bukan hardcode. Staging memakai domain bawaan Coolify (sslip.io).
2. **Moderasi**: pakai fitur bawaan Forem dulu selama beta undangan. **Antrean tinjauan pra-terbit + status "Perlu Revisi" dipindah ke fase lanjutan F7** (setelah deploy staging).
3. **Object storage**: **Cloudflare R2** (S3-compatible). Kredensial lewat ENV/Coolify, jangan ditulis di repo.

## Status fase
| Fase | Status |
| :--- | :--- |
| F0 Setup repo & dev env | Selesai (lihat `docs/HANDOFF.md`) |
| F1 Fondasi konfigurasi | **Selesai** ✅ (lihat `docs/HANDOFF.md`) |
| F2 Beranda editorial | **Selesai** ✅ (6 Des 2026; belum di-deploy ke staging) |
| F3 Kartu & halaman baca | **Selesai** ✅ (6 Des 2026; sudah di-deploy ke staging) |
| F4 Profil penulis & form tulis | **Selesai** ✅ (6 Des 2026; sudah di-deploy ke staging) |
| F5 Kurasi & moderasi | Implementasi lokal di `staging`, verifikasi RSpec berbasis database tertahan |
| F6 Deploy staging | **Selesai** (7 Des 2026): HTTPS, backup R2, uji unggah, SMTP Brevo. Sisa di luar F6: URL publik R2 produksi (butuh domain) |
| F7 Moderasi lanjutan | Implementasi F7a–F7c di `staging` (flag `opini_review` mati; belum di-deploy) |
| F12 Jenis tulisan, sumber, dan tanggapan | Di-commit di `staging` (a622f7164), flag `opini_article_kinds` mati, belum di-deploy. Lihat [HANDOFF](HANDOFF.md#f12--jenis-tulisan-sumber-dan-tanggapan) |
| F11 Lencana Penulis Terpercaya | Di-commit di `staging` (376e6ba84), flag `opini_badges` mati, belum di-deploy. Lihat [HANDOFF](HANDOFF.md#f11--lencana-penulis-terpercaya) |
| F10 Topik Pilihan + Kegiatan | Di-commit di `staging` (fd335731d), flag `opini_programs` mati, belum di-deploy. Lihat [HANDOFF](HANDOFF.md#f10--topik-pilihan-campaign-dan-kegiatan-ringan) |
| F9 Reaksi bermakna + Nilai Tertinggi | Di-commit di `staging` (19443508b), flag `opini_reactions` mati, belum di-deploy. Lihat [HANDOFF](HANDOFF.md#f9--reaksi-bermakna-berbahasa-indonesia--widget-nilai-tertinggi) |
| F8 Kurasi terlihat | Di-commit di `staging` (ef3dca66a), flag `opini_curation` mati, belum di-deploy. Lihat [HANDOFF](HANDOFF.md#f8--kurasi-terlihat-pilihan-artikel-utama-diangkat-kembali) dan [kriteria-kurasi.md](kriteria-kurasi.md) |
| OD-18 Slot billboard beranda editorial | Di-commit di `staging` (3472b8a8a); lihat [HANDOFF](HANDOFF.md) |
| OD-19 Beranda ala kumparan | Fase 1 di-commit di `staging` (a1cef06f5): story, kanal, Liputan Khusus, Artikel Pilihan, Konten Populer, Topik Pilihan, halaman admin Beranda Opini. Fase 2 (Ikuti Polling Ini, Tonton Video Populer via `Settings::Opini.video_urls`) di-commit di `staging` (1df2b8984), belum di-deploy. Lihat [HANDOFF](HANDOFF.md#od-19-fase-2---polling-dan-video) |
| OD-21 404 pada tulisan menunggu tinjauan | Diperbaiki dan di-commit di `staging`, belum di-deploy: co-author dan peninjau berwenang (moderator kanal/super moderator) kini dialihkan ke pratinjau dengan banner status, bukan 404; anonim/pengguna lain tetap 404. Lihat [HANDOFF](HANDOFF.md#od-21---404-pada-tulisan-menunggu-tinjauan) |
| OD-22 Survei aktif di Ikuti Polling Ini | Di-commit di `staging`, belum di-deploy: Survei aktif terbaru (Admin > Kelola Survei) tampil di section polling beranda dan mengalahkan poll tulisan; tanpa survei aktif kembali ke poll tulisan. Lihat [HANDOFF](HANDOFF.md#od-22---survei-aktif-di-ikuti-polling-ini) |
| OD-20 Banner slideshow bawah navbar | Di-commit di `staging`, belum di-deploy: placement billboard `header_banner`, slideshow di semua halaman publik. Lihat [HANDOFF](HANDOFF.md#od-20---banner-slideshow-bawah-navbar) |

## F0 — Setup repo & dev env (selesai)
Fork `seha22/opini-portal`, branch `staging`, lingkungan dev (Ruby 3.3.14, Node 22.23.4, PostgreSQL 17 + pgvector, Redis), `db:prepare` + seed, smoke test RSpec, `AGENTS.md`/`CLAUDE.md`, dokumen proyek.
Acceptance: server dev HTTP 200, spesifikasi RSpec kecil lulus.

## F1 — Fondasi konfigurasi tanpa ubah kode inti ✅ (selesai 6 Des 2026)
Spec bag. 1.1 (daftar kanal), 3.4 (halaman tata kelola).
- Nama/branding portal ("Opini Portal", sementara) lewat Settings admin: nama komunitas, deskripsi, logo, warna.
- Locale default bahasa Indonesia; tambah file locale `id` bila belum ada (cek `config/locales`).
- 9 kanal resmi sebagai tag terkurasi/moderated tags: `opini`, `nasional`, `ekonomi`, `teknologi`, `humaniora`, `budaya`, `kesehatan`, `perjalanan`, `hiburan`.
- Navigasi kanal (Navigation Links admin).
- Halaman Pedoman Komunitas & Komentar, Ketentuan Penggunaan, Kebijakan Privasi, Kontak Pengaduan via fitur Pages Forem.
- Batas maksimum **4 tag** per artikel.
- Acceptance (bag. 1.3, 3.4): daftar kanal resmi tersedia dan konsisten di navigasi serta halaman tag; keempat halaman tata kelola dapat diakses dari footer/navigasi.

## F2 — Beranda editorial ✅
Selesai 6 Des 2026, belum di-deploy ke staging. [docs/opini-f2-plan.md](opini-f2-plan.md)

Spec bag. 1.2–1.3.
- Header + navigasi kanal (responsif), topik tren, hero/headline + pilihan, feed Terbaru / Terpopuler / Pilihan, sidebar (terpopuler, kanal & topik, penulis aktif/ajakan menulis), footer, caching.
- Acceptance (bag. 1.3): headline, feed, sidebar tanpa tumpang tindih/overflow horizontal di desktop & mobile; memakai caching yang ada agar query beranda ringan.

## F3 — Kartu artikel & halaman baca
Selesai 6 Des 2026, sudah di-deploy ke staging (detail di HANDOFF).
Spec bag. 2.
- Kartu: cover 16:9 `object-cover` + fallback, badge kanal, excerpt, footer penulis + metrik.
- Halaman baca: tipografi 680–760px / 18px, share WhatsApp & salin tautan, author bio card, artikel terkait, meta/Open Graph.
- Acceptance (bag. 2.3): kartu rapi tanpa gambar terdistorsi; halaman baca nyaman, tidak terhalang elemen fixed/sticky di mobile, menampilkan blok penulis, reaksi, artikel terkait, komentar.

## F4 — Profil penulis & form tulis
Selesai dan di-deploy ke staging 6 Des 2026 (editor v2 dipaksa saat `opini_editor` aktif). Flag: `opini_editor`, `opini_profile`; migrasi `main_image_caption` + `curator_note`.
Spec bag. 4.
- Profil: header + statistik, tab Terbit / Pilihan / Tentang.
- Editor: cover + keterangan/sumber (kolom baru), lead (pakai field `description` bawaan), pilih kanal utama, tag tambahan maks 3, catatan untuk kurator.
- Acceptance (bag. 4.3): profil lengkap; form mendukung cover + sumber, kanal utama, tag, draft, pratinjau, terbit dengan validasi jelas.

## F5 — Kurasi & moderasi (pakai bawaan Forem)
Spec bag. 3 (kecuali butir yang dipindah ke F7).
- Pilihan (`featured` bawaan), laporan, penyaringan spam bawaan, kunci diskusi, dan sanksi bertahap memakai izin Forem. F5 menambahkan panduan, lokalisasi, catatan kurator di halaman moderasi, ringkasan pedoman di area komentar, dan task opsional moderator kanal. Rincian di [Panduan Moderasi](panduan-moderasi.md).
- F5b: tag moderator kanal resmi boleh menyembunyikan/memunculkan komentar dan mengunci/membuka kunci diskusi pada artikel kanalnya (flag `opini_channel_mod`; keputusan user). Lihat [Panduan Moderasi](panduan-moderasi.md) dan HANDOFF F5b.
- Antrean prioritas khusus untuk komentar akun baru, tautan, atau banyak laporan masih memerlukan keputusan produk. Forem menyediakan filter spam dan batas laju.
- Acceptance (bag. 3.5): moderator/admin dapat meninjau laporan, menandai artikel pilihan, menyembunyikan konten/komentar, hak akses sesuai peran; pembaca dapat melapor dan membaca pedoman.
- ~~Antrean tinjauan pra-terbit + status Perlu Revisi~~ → dipindah ke **F7** (keputusan user).

## F6 — Deploy staging Coolify
Spec bag. 5.
- Layanan: web, Sidekiq, PostgreSQL (+pgvector), Redis.
- Object storage: Cloudflare R2 (S3-compatible), kredensial via ENV Coolify.
- Domain: bawaan Coolify/sslip.io.
- Tuning worker/thread untuk 2 vCPU / 12 GB; cek RAM VPS sebelum deploy.
- Acceptance: staging dapat diakses, unggah cover tersimpan di R2 dan bertahan setelah redeploy, Sidekiq memproses job.
- **Status (6 Des 2026): sebagian selesai.** Staging live di Coolify (project `opini-portal`, env `staging`,
  app `opini-portal-staging`, compose `docker-compose.coolify-staging.yml`) di
  `http://opini-staging.168.110.210.173.sslip.io` (saat itu HTTP; kini HTTPS, lihat update). Service web/sidekiq/postgres(pgvector pg17)/redis jalan.
  Storage gambar = Cloudflare R2 bucket `opini-portal-staging` (privat) via proxy app `/storage/*`.
  Sisa: uji unggah cover nyata ke R2 + bertahan setelah redeploy, URL publik R2 (r2.dev/domain kustom) untuk produksi,
  TLS/HTTPS, SMTP. Detail operasional di `deploy/coolify/README.md` dan `docs/HANDOFF.md`.
- **Update 7 Des 2026:** staging `https://opini-staging.168.110.210.173.sslip.io` (Let's Encrypt), backup Postgres harian ke R2, unggah cover ke R2 bertahan setelah redeploy, SMTP Brevo aktif (`noreply@elzyna.com`). Sisa terkait produksi: URL publik R2 (butuh domain).

## F7 — Moderasi lanjutan (setelah staging live)
Spec bag. 3.1–3.2.
- Antrean tinjauan pra-terbit (akun baru / konten terflag) dan status **Perlu Revisi** dengan catatan revisi spesifik ke penulis.
- Graduasi kepercayaan (trust level) untuk kelancaran penerbitan.
- Acceptance (bag. 3.5): penulis dapat menyimpan draft, mengajukan, dan menerima catatan revisi; moderator meninjau antrean.
- Status: F7a–F7c sudah di-commit di `staging` (flag `opini_review` mati; belum di-deploy). Rincian di [HANDOFF](HANDOFF.md#f7c) dan [Panduan Moderasi](panduan-moderasi.md).

## Rencana perbaikan UI/UX (audit 9 Des 2026)
Perencanaan perbaikan dari audit UI/UX user: hasil verifikasi 8 butir backlog (2 kritis, 4 tinggi, 1 sedang, 1 rendah), usulan tambahan T-01 sampai T-11, fase UX1 sampai UX6, dan pertanyaan keputusan Q1 sampai Q12. Belum ada perubahan kode. Lihat [rencana-uiux.md](rencana-uiux.md).

## Hal yang masih menunggu keputusan user
- Nama final & domain produksi (sementara "Opini Portal"; branding staging yang sudah dipasang admin adalah DikabarinAja dan tidak boleh ditimpa).
- Detail kebijakan sanksi bertahap dan isi teks halaman tata kelola (F1/F5).
- SMTP Brevo staging sudah aktif (noreply@elzyna.com).
- Usulan fase setelah F7 (F8–F12) di bagian bawah: belum disetujui. Keputusan terkait: label kurasi, kata nilai/reaksi, verifikasi penulis, monetisasi, Premium, dan event luring. Rincian di [`docs/analisis-kompasiana.md`](analisis-kompasiana.md).

## Usulan fase lanjutan (F8–F12 dikerjakan 9 Des 2026 atas permintaan user; keputusan default di bawah masih perlu konfirmasi)

Ditulis 7 Desember 2026 setelah perbandingan dengan Kompasiana. **Jangan dikerjakan sebelum pemilik portal memilih fase.** Analisis lengkap, tabel kesenjangan, ide pembeda, acceptance criteria, dan risiko merge ada di [`docs/analisis-kompasiana.md`](analisis-kompasiana.md).

Usulan urutan: lanjut ke **F7** (antrean pra-terbit + Perlu Revisi), baru kemudian:

| Fase | Isi ringkas | Effort | Catatan |
| :--- | :--- | :--- | :--- |
| F8 | Kurasi terlihat: Pilihan, Headline/Artikel Utama, artikel lawas yang diangkat, badge di kartu | M | Fondasi `featured` Forem + hero F2 |
| F9 | Reaksi bermakna berbahasa Indonesia + widget nilai teratas | M | Konfigurasi `reactions.yml` + tampilan; jangan ganti slug ceroboh |
| F10 | Topik Pilihan (Campaign) dan kegiatan ringan (Event/Pages) | S–M | Inti event luring adalah operasional |
| F11 | Lencana penulis terpercaya, tanpa unggah identitas | M | Badge Forem + profil F4 |
| F12 | Pembeda: label Opini vs Fakta, sumber wajib, tanggapi artikel/debat | M | Menyentuh editor F4, wajib flag |

Cadangan, bukan antrean dekat: dasbor analitik yang lebih jelas, billboard iklan, audio artikel. Monetisasi setara K-Rewards dan Premium berbayar hanya setelah keputusan eksplisit (effort L). Pesan pribadi dalam situs dan aplikasi toko tidak dianjurkan pada tahap ini.

Tiga ide pembeda yang diutamakan: (1) label opini vs fakta plus sumber wajib, (2) kurasi transparan dan mentor lewat F7, (3) debat atau tanggapan terstruktur antarartikel.

## Keputusan default F8-F12 (perlu konfirmasi user)

Diambil orkestrator agar fase bisa jalan; user dapat mengubahnya.

- **F8** Tiga label: Pilihan (= `Article#featured` bawaan, semantik tidak diubah), Artikel Utama (headline), Diangkat Kembali.
- **F8** Artikel Utama maks 5 slot aktif (`Opini::Curation::HEADLINE_SLOTS`), hanya dari Pilihan; menandai Utama memastikan `featured`, mencabut Pilihan mencabut Utama; bila penuh, Utama tertua turun otomatis (tetap Pilihan, dicatat di log).
- **F8** Diangkat Kembali hanya untuk tulisan terbit ≥ 30 hari; maks 4 tampil di beranda (terbaru diangkat dulu); tidak mengubah `published_at` dan tidak menimpa urutan Pilihan.
- **F8** Yang boleh menandai/mencabut Utama dan Diangkat: admin, super_admin, super moderator (slot bersifat situs); moderator kanal tidak. Tombol Pilihan juga ada di panel kurasi untuk staf yang sama.
- **F8** Tidak ada otomatisasi Pilihan (menunggu F11).
- **F8** Kriteria kurasi tertulis di `docs/kriteria-kurasi.md`; halaman publik "Kriteria Kurasi" (`/kriteria-kurasi`) berstatus DRAFT, dibuat saat `opini:curation:enable`.
- **F8** (turunan implementasi) Utama/Diangkat tidak melewati filter skor/akun spam feed karena kurasi manusia; riwayat cukup kolom `*_by_id` + log Rails.
- **F9** Slug reaksi di `config/reactions.yml` tidak berubah; hanya label tampilan yang diganti saat flag `opini_reactions` nyala: like=Bermanfaat, unicorn=Inspiratif, exploding_head=Mencerahkan, raised_hands=Setuju, fire=Tajam. Satu pembaca boleh memberi beberapa nilai; tidak ada nilai negatif publik; readinglist tetap terpisah dan bukan nilai.
- **F9** Kosakata "nilai" untuk agregat ("12 nilai") di kartu dan tombol "Beri nilai"; kata "reaksi" tetap di tempat teknis (URL, admin, kode).
- **F9** Widget "Nilai Tertinggi": 5 artikel terbit (bukan spam/terjadwal) dengan nilai publik terbanyak yang diberikan dalam 24 jam terakhir (`Opini::Reactions::TOP_RATED_WINDOW`, bukan 12 jam Kompasiana karena situs kecil), hanya artikel terbit ≤ 7 hari, minimal 1 nilai, tidak dirender bila kosong, cache 10 menit.
- **F10** Nama program "Topik Pilihan"; satu topik aktif sekali waktu memakai `Settings::Campaign` bawaan (display_name = judul, featured_tags[0] = tag utama, call_to_action = ajakan, url = tautan opsional http(s)/relatif, sidebar_enabled = aktif, articles_expiry_time = masa tayang minggu). Tanpa model baru; admin tetap bisa memakai Admin > Customization > Campaign.
- **F10** Kegiatan/kompetisi ringan memakai model `Event` bawaan (+ Pages). Tanpa hadiah uang, pendaftaran berbayar, atau operasional luring di kode; kompetisi berhadiah menunggu keputusan user.
- **F10** Daftar tulisan topik = halaman tag bawaan `/t/<tag>`; tombol "Tulis tentang topik ini" = `/new/<tag>` bawaan Forem (prefill tag); banner beranda memuat 5 tulisan terbaru bertag utama dalam masa tayang. Ajakan di editor hanya teks (tag tidak dipaksa).
- **F10** Widget "Kegiatan" di sidebar beranda: maks 3 Event `published` dengan `end_time` > sekarang, urut `start_time`; tersembunyi bila kosong.
- **F10** Halaman bantuan "Program Topik Pilihan & Kegiatan" (`/program-topik`) berstatus DRAFT, dibuat saat `opini:programs:enable`.
- **F9** Ikon bawaan dipertahankan (hanya label diganti): mengganti ikon menyentuh aset SVG bersama dan JS `articleReactions` yang berisiko; dapat dilakukan belakangan.
- **F11** Nama lencana Penulis Terpercaya dengan slug `penulis-terpercaya`, menggunakan Badge dan BadgeAchievement Forem. Tanpa unggah KTP, pindaian identitas, atau penyimpanan nomor identitas.
- **F11** Admin memberi lencana secara manual lewat Admin > Badges atau rake. Task `opini:badges:candidates` hanya menampilkan kandidat.
- **F11** Kandidat berusia akun minimal 60 hari, memiliki minimal 5 artikel terbit dan 2 di antaranya Pilihan atau Artikel Utama (satu artikel dihitung sekali). Dengan F8 mati, hitung dari `featured`. Kandidat harus memiliki nama, foto profil, ringkasan, dan minimal satu tautan situs atau sosial, serta bebas dari peran `suspended`, `spam`, dan `comment_suspended`. Riwayat penghapusan artikel oleh moderator enam bulan tidak dapat ditentukan secara murah dari data Forem. Admin memeriksa kualitas, foto, dan kepatuhan sebelum memberi lencana.
- **F11** Admin dapat mencabut lencana saat pedoman dilanggar. Task `opini:badges:revoke[username,alasan]` menghapus achievement dan mencatat alasan di log Rails. Lencana menjadi sinyal publik. Peran F7 `opini_trusted_writer` tetap dikelola terpisah untuk antrean tinjauan.
- **F11** Verifikasi figur publik dan lembaga ditunda. Alur manual menunggu keputusan user.

- **F12** Empat jenis tulisan `opini` (Opini), `fakta` (Fakta untuk laporan/reportase berbasis data atau peristiwa), `pengalaman` (Pengalaman), dan `fiksi` (Fiksi).
- **F12** Jenis wajib pada penerbitan artikel lengkap baru, termasuk penerbitan dari draf dan pengajuan F7. Artikel yang sudah terbit saat flag dinyalakan tetap boleh diedit tanpa jenis dan tampil tanpa label.
- **F12** Satu URL atau rujukan tertulis per baris, maksimal 20 baris dan 500 karakter per baris. Tulisan Fakta wajib punya sumber atau memilih Belum terverifikasi dengan sumber kosong. Halaman baca menampilkan peringatan untuk opsi tersebut. Jenis lain boleh punya sumber. Tautan HTTP(S) memakai `rel="nofollow ugc noopener"`.
- **F12** Pengguna yang masuk dapat membuka editor dengan artikel publik asal terisi. Setiap tulisan mengarah ke satu asal dan menampilkan maksimal lima tanggapan langsung yang terbaru beserta totalnya. Tanggapan dapat ditanggapi lagi. Notifikasi untuk penulis asal menjadi usulan tindak lanjut.
- **F12** Sumber gambar di dalam badan tulisan belum wajib. Dukungan caption sampul F4 tetap berlaku.
