# Checklist QA Rilis (UX-08)

Berdasarkan checklist audit UI/UX bagian 05. Kolom "after" diisi orkestrator setelah deploy UX6 ke staging (Lighthouse 12, perangkat dan jaringan sama dengan pengukuran "before"). Pengukuran "before": 10 Des 2026 pada staging; rincian di `/workspace/uiux-a11y/before-details.txt`, JSON di `/workspace/uiux-a11y/before/`.

## 1. Skor Lighthouse

Format sel: skor. Kolom LCP dalam detik.

| Halaman | Perangkat | Perf (before) | Perf (after) | A11y (before) | A11y (after) | Best Pract. (before) | Best Pract. (after) | SEO (before) | SEO (after) | LCP (before) | LCP (after) |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Artikel | desktop | 55 | 83 (93) | 96 | 96 | 78 | 100 | 100 | 100 | 9,3 | 2,1 (1,3) |
| Artikel | mobile | 81 | 65 (85) | 100 | 100 | 79 | 100 | 100 | 100 | 3,8 | 8,7 (3,8) |
| Beranda | desktop | 94 | 99 | 97 | 97 | 78 | 100 | 100 | 100 | 1,1 | 0,6 |
| Beranda | mobile | 92 | 92 | 100 | 100 | 79 | 100 | 100 | 100 | 2,7 | 2,7 |
| Kanal `/t/<kanal>` | desktop | 95 | 99 | 91 | 96 | 78 | 100 | 100 | 100 | 0,9 | 0,5 |
| Kanal `/t/<kanal>` | mobile | 97 | 92 | 96 | 100 | 79 | 100 | 100 | 100 | 1,8 | 2,5 |
| Masuk `/enter` | desktop | 97 | 98 | 92 | 100 | 78 | 100 | 92 | 100 | 0,7 | 0,4 |
| Masuk `/enter` | mobile | 81 | 98 | 92 | 100 | 79 | 100 | 92 | 100 | 4,4 | 1,8 |
| Profil | desktop | 93 | 98 | 97 | 97 | 78 | 100 | 100 | 100 | 1,1 | 0,6 |
| Profil | mobile | 88 | 89 (94) | 100 | 100 | 79 | 100 | 100 | 100 | 3,4 | 3,4 (2,9) |

Catatan pengukuran "after": 10 Des 2026 sekitar 13.40 WIB, setelah deploy staging `bb7b017b1` dan `opini:uiux:apply`. Satu run per halaman; artikel dan profil diukur ulang (after2) karena run pertama artikel mobile menurun tajam (perf 65, LCP 8,7 dtk) dan profil desktop gagal (PROTOCOL_TIMEOUT). Angka dalam kurung = run ulang. Variasi antar-run besar (jaringan/server staging), jadi skor performa satu run tidak boleh dibaca sebagai regresi atau peningkatan pasti. JSON: `/workspace/uiux-a11y/after/` dan `/workspace/uiux-a11y/after2/`.

Target kelulusan UX6 (bukan jaminan): Best Practices >= 95 (hilangnya mixed content `http://`), SEO `/enter` 100 (meta description), Accessibility >= 98 di semua halaman.

## 2. Audit temuan teknis (dari Lighthouse "before")

| Audit | Temuan sebelum | Perbaikan UX6 | Terverifikasi (after) |
| :--- | :--- | :--- | :--- |
| `is-on-https` / mixed content | logo, cover artikel 1-5, avatar user 1 memakai `http://` | langkah data `https_asset_urls` (`opini:uiux:apply`) | [x] lulus di semua halaman; curl: 0 kemunculan `http://opini-staging` di 19 halaman |
| `link-name` | tautan Algolia di form pencarian tanpa nama | `aria-label` di `SearchForm.jsx` | [ ] **belum**: tautan server-rendered di `app/views/layouts/_top_bar.html.erb` (baris 51) masih tanpa aria-label dan tanpa teks (branding Algolia mati); hanya komponen JS `SearchForm.jsx` yang diperbaiki. Perbaikan kecil tersisa (belum dikerjakan/deploy) |
| `label-content-name-mismatch` | tombol ikuti dan tombol aksi artikel | label ikuti diawali teks terlihat; aria-label tombol aksi dihapus (nama dari teks terlihat) | [x] tidak muncul lagi |
| `heading-order` `/t/<kanal>` | h3 sidebar langsung setelah h1 | h3 menjadi h2 (kelas sama) | [x] tidak muncul lagi |
| `link-in-text-block` | tautan dalam teks hanya beda warna | garis bawah lewat `_a11y.scss` | [x] tidak muncul lagi |
| `color-contrast` `/enter` | teks keterangan grey-500 | `--card-color-secondary` lewat `_a11y.scss` | [x] tidak muncul lagi |
| `meta-description` `/enter` | kosong | `content_for :page_meta` dari locale | [x] SEO /enter 100 |
| `unsized-images` logo | `img.site-logo__img` tanpa width/height | width/height dari rasio logo; langkah `logo_aspect_ratio` mengisi rasio bila kosong | [x] logo header 160x80. Sisa: logo halaman `/enter` (`img.registration__logo`) masih tanpa ukuran |
| `lcp-lazy-loaded` profil | kartu pertama `loading="lazy"` | kartu pertama eager + `fetchpriority="high"` | [x] tidak muncul lagi |
| `total-byte-weight` / `uses-optimized-images` | avatar user 4 asli 1,98 MB; cover PNG 600 KB | unggahan avatar baru dibatasi 1600 px. Berkas lama TIDAK diubah (butuh unggah ulang atau imgproxy) | [ ] masih: avatar 1,98 MB dan cover PNG 600 KB lama |

## 3. Responsif (lebar 360, 390, 768, 1280 px)

Periksa halaman: beranda, kanal berisi, kanal kosong, artikel (dengan dek dan sampul), profil dengan dan tanpa bio, `/enter`, `/enter?state=new-user`, halaman bantuan (`/about`, `/code-of-conduct`).

| Pemeriksaan | 360 | 390 | 768 | 1280 |
| :--- | :---: | :---: | :---: | :---: |
| Tidak ada scroll horizontal pada halaman (kecuali baris kanal yang memang dapat digeser) | [ ] | [ ] | [ ] | [ ] |
| Baris kanal beranda dapat digeser, kanal aktif terlihat | [ ] | [ ] | [ ] | [ ] |
| Hero: judul tidak terpotong, gambar tidak meloncat (CLS) | [ ] | [ ] | [ ] | [ ] |
| Kartu daftar: gambar, judul, meta tidak bertumpuk | [ ] | [ ] | [ ] | [ ] |
| Halaman baca: lebar teks nyaman (720px di desktop), gambar tidak melebihi layar | [ ] | [ ] | [ ] | [ ] |
| Tidak ada elemen `fixed` yang menutupi teks artikel | [ ] | [ ] | [ ] | [ ] |
| Target sentuh tombol/tautan minimal 44x44 px (ikuti, bagikan, tab) | [ ] | [ ] | n/a | n/a |
| Breadcrumb tampil (>= 640px) / tersembunyi (< 640px) sesuai desain | [ ] | [ ] | [ ] | [ ] |
| Footer: atribusi Forem terbaca dan tertaut | [ ] | [ ] | [ ] | [ ] |

## 4. Keyboard dan pembaca layar

- [ ] Tab dari awal halaman: tautan "Lompat ke konten" muncul pertama, Enter memindahkan fokus ke `#main-content`.
- [ ] Urutan tab logis di header, bilah kanal, hero, feed, sidebar, footer. Tidak ada jebakan fokus.
- [ ] Setiap tautan dan tombol punya indikator fokus terlihat (cincin `--focus`, kontras >= 3:1 terhadap latar).
- [ ] Menu "..." artikel, dropdown akun, dan modal dapat dibuka/ditutup dengan keyboard (Enter/Esc), fokus kembali ke pemicu.
- [ ] Tombol ikuti: pembaca layar membaca "Ikuti <nama>" / "Mengikuti <nama>" dan status `aria-pressed`.
- [ ] Tombol reaksi artikel: nama terbaca sebagai jumlah + "Beri nilai" / "Lompat ke Komentar" / "Simpan".
- [ ] Urutan heading: satu h1 per halaman, tanpa lompat level (khusus kanal: h1 lalu h2 sidebar).
- [ ] Gambar dekoratif `alt=""`, gambar bermakna beralt (logo beralt nama portal, sampul artikel beralt).
- [ ] Zoom 200% dan teks diperbesar 200%: tidak ada konten terpotong.

## 5. Kontras dan warna

- [ ] Teks isi >= 4,5:1 (terang dan gelap); teks besar dan komponen UI >= 3:1.
- [ ] Teks keterangan di `/enter` (persetujuan, italik) lolos `color-contrast` (axe).
- [ ] Meta kartu (`--opini-card-soft` / `--base-70`) lolos di latar putih dan tema gelap.
- [ ] Tautan dalam teks terlihat berbeda dari teks sekitar tanpa bergantung pada warna (garis bawah).
- [ ] Mode gelap: badge kanal, tab aktif, dan fokus tetap terbaca.

## 6. Core Web Vitals (target p75, belum diukur pada data lapangan)

| Metrik | Target | Lab (after) | Catatan |
| :--- | :--- | :--- | :--- |
| LCP | <= 2,5 dtk | | hero beranda, cover artikel, kartu pertama profil sudah eager + `fetchpriority="high"` |
| INP | <= 200 ms | | |
| CLS | <= 0,1 | | logo kini punya width/height; gambar kartu sudah punya width/height |
| TBT (lab) | <= 200 ms | | |

## 7. SEO teknis

- [ ] `grep 'http://<domain-staging>'` pada HTML beranda, kanal, artikel, profil, `/enter` = 0.
- [ ] `og:image` dan `twitter:image` artikel memakai `https://`.
- [ ] `/enter` dan `/enter?state=new-user` punya `<meta name="description">` tidak kosong.
- [ ] JSON-LD `BreadcrumbList` dan `Article` valid (Rich Results Test atau validator Schema.org).
- [ ] `canonical` benar, `robots` tidak memblokir halaman publik, `sitemap.xml` terbit.

## 8. Catatan di luar cakupan UX6 (belum dikerjakan)

- Gambar besar yang sudah terunggah (avatar user 4 1,98 MB, cover PNG 600 KB): butuh unggah ulang atau layanan gambar (imgproxy/Cloudinary). Lihat pertanyaan infra di `docs/HANDOFF.md` bagian UX6.
- CSS bawaan Forem render-blocking dan sebagian tidak terpakai (`crayons`, `minimal`): pipeline aset tidak diubah.
- Usability test dengan pengguna nyata (kontributor dan pembaca): belum dijadwalkan.
