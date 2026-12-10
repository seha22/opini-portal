# Token Desain Opini Portal (T-10)

Dokumen ini mencatat token yang SUDAH ADA di `app/assets/stylesheets/opini/*.scss` dan token bawaan Forem yang dipakainya. Tidak ada nilai yang diubah dan tidak ada token baru: warna brand, logo, dan font tetap seperti sekarang (keputusan Q7). Warna brand dan logo berasal dari Settings admin, bukan dari berkas ini, jadi nilai heksa brand tidak dicantumkan.

Cara membaca: kolom "Nilai" adalah nilai di berkas sumber (sering menunjuk token Forem). Kolom "Dipakai di" adalah komponen utama. Jumlah pemakaian = jumlah `var(--token)` di `opini/*.scss` per 10 Des 2026.

## 1. Token `--opini-*`

Token ini didefinisikan per cakupan (selektor), bukan di `:root`. Nama yang sama dengan nilai sama muncul di beberapa cakupan karena tiap berkas SCSS bisa dimuat sendiri.

### Warna (semuanya alias ke token tema Forem, ikut mode terang dan gelap)

| Token | Nilai | Cakupan (berkas) | Pemakaian |
| :--- | :--- | :--- | :--- |
| `--opini-ink` | `var(--body-color)` | `.opini-channel-bar, .opini-trending, .opini-home` (`_home.scss`), `.opini-profile` (`_profile.scss`) | teks utama beranda, bilah kanal, profil |
| `--opini-ink-soft` | `var(--base-60)` | sama dengan di atas | teks sekunder, meta, tab tidak aktif |
| `--opini-soft` | `var(--base-70)` | `.opini-article` (`_article.scss`) | teks sekunder halaman baca (lebih gelap dari `ink-soft`) |
| `--opini-line` | `var(--divider)` | `_home.scss`, `_profile.scss`, `_article.scss` | garis pemisah, batas modul |
| `--opini-accent` | `var(--accent-brand)` | `_home.scss`, `_profile.scss`, `_article.scss` | warna brand: garis bawah tab aktif, tautan, penanda |
| `--opini-card-ink` | `var(--body-color)` | `.opini-card` (`_card.scss`) | judul dan isi kartu |
| `--opini-card-soft` | `var(--base-70)` | `.opini-card` | meta kartu (penulis, waktu, bacaan) |
| `--opini-card-line` | `var(--divider)` | `.opini-card` | garis kartu |
| `--opini-card-accent` | `var(--accent-brand)` | `.opini-card` | badge kanal, fokus |
| `--opini-fallback-bg`, `--opini-fallback-fg` | diisi sebaris per kartu dari warna kanal (`opini_cover_fallback_style`, hanya heksa valid) | `.opini-card__fallback` | latar dan huruf awal kanal saat artikel tanpa cover |

Nilai terang/gelap token Forem yang dirujuk: `--body-color` grey-900 / grey-50, `--base-60` `#717171` / `#a3a3a3`, `--base-70` `#575757` / `#bdbdbd`, `--divider` grey-200 / grey-700, `--accent-brand` dari Settings (gelap: indigo-500).

### Tipografi

| Token | Nilai | Cakupan | Pemakaian |
| :--- | :--- | :--- | :--- |
| `--opini-serif` | `Georgia, 'Iowan Old Style', 'Palatino Linotype', 'Times New Roman', serif` | `.opini-home`, `.opini-card`, `.opini-article`, `.opini-article-footer`, `.opini-profile` | judul bersuara editorial (tumpukan font sistem, tanpa unduhan font). Isi tetap sans Forem. |
| `--opini-accent-underline` | `2px` | `_home.scss`, `_profile.scss` | tebal garis bawah tab dan tautan aktif |

Skala ukuran teks yang dipakai opini (token Forem, `config/_variables.scss`): `--fs-xs` 12px, `--fs-s` 14px, `--fs-base` 16px, `--fs-l` 18px, `--fs-xl` 20px, `--fs-2xl` 24px, `--fs-3xl` 30px. Bobot: `--fw-medium` 500, `--fw-bold` 700. Nilai literal yang ada di opini (bukan token): tubuh artikel `1.125rem` (18px) dengan `line-height: 1.75`; judul kartu besar `line-height: 1.15`; judul kartu daftar `1.25`; bilah kanal `0.8125rem` (13px, supaya 9 kanal + Beranda + Tulis muat di 1280px).

### Spasi dan tata letak

| Token | Nilai | Cakupan | Pemakaian |
| :--- | :--- | :--- | :--- |
| `--opini-read-width` | `45rem` (720px) | `.opini-article` | lebar kolom baca, judul, dek, kaki artikel |
| `--opini-read-pad` | `clamp(var(--su-4), 5vw, var(--su-8))` | `.opini-article` | bantalan horizontal kolom baca (16px sampai 48px) |
| `--opini-hero-gap` | `var(--su-6)` (24px) | `.opini-home` (blok hero) | jarak antar kartu hero |

Skala spasi Forem yang dipakai (`--su-*`): 1 = 4px, 2 = 8px, 3 = 12px, 4 = 16px, 5 = 20px, 6 = 24px, 7 = 32px, 8 = 48px.

Lebar maksimum literal: beranda dan bilah kanal `1280px`; profil `60rem` (960px); bio profil `40rem`; kolom sidebar beranda `320px` (sidebar hero `minmax(260px, 1fr)`); grid kartu daftar `minmax(0, 15rem) minmax(0, 1fr)` (>= 768px); cover kartu rasio `16 / 9` (large 1000x563, list 480x270, lihat `Opini::CardHelper::COVER_SIZES`).

### Radius dan bayangan

| Token | Nilai | Pemakaian |
| :--- | :--- | :--- |
| `var(--radius)` (Forem) | `0.375rem` (6px) | cover kartu, gambar artikel, kotak kutipan |
| `50%` (literal) | lingkaran | avatar penulis |
| `999px` (literal) | pil | tab/chip kanal |

Opini tidak memakai bayangan (`box-shadow`): desain editorial memakai garis (`--opini-line`) bukan elevasi. Token bayangan Forem (`--shadow-1`, `--shadow-2`, `--shadow-smooth`) tersedia tetapi tidak dipakai di `opini/*.scss`.

### Fokus dan aksesibilitas (UX6)

| Token/aturan | Nilai | Pemakaian |
| :--- | :--- | :--- |
| `var(--focus)` (Forem) | `var(--accent-brand)` (gelap: `--accent-brand-lighter`) | cincin fokus keyboard `outline: 2px solid var(--focus); outline-offset: 2px` untuk `a/button[class*='opini-']` (`_a11y.scss`) |
| `var(--card-color-secondary)` (Forem) | grey-700 (gelap: grey-300) | teks keterangan di halaman masuk menggantikan `.color-secondary` (grey-500) agar kontras cukup |

## 2. Breakpoint

Sumber: `app/assets/stylesheets/config/_import.scss`. Opini memakai pendekatan mobile-first (`min-width`), kecuali dua blok `max-width`.

| Variabel SCSS | Nilai | Dipakai di opini untuk |
| :--- | :--- | :--- |
| `$breakpoint-xs` | 480px | (tidak dipakai opini) |
| `$breakpoint-s` | 640px | breadcrumb artikel muncul (literal `640px` di `_article.scss`) |
| `$breakpoint-m` | 768px | kartu daftar menjadi dua kolom (gambar di kiri), profil, program, kurasi, editor (`768px` literal) |
| `$breakpoint-l` | 1024px | beranda dua kolom (hero + sidebar 320px), tinjauan |
| `$breakpoint-xl` | 1280px | di bawahnya bilah kanal dapat digeser horizontal (`max-width: $breakpoint-xl - 1`) |

Lebar uji QA: 360, 390, 768, 1280 px (lihat `docs/qa-rilis.md`).

## 3. Pedoman pemakaian

1. Gunakan alias token Forem (`--body-color`, `--base-*`, `--divider`, `--accent-brand`) lewat token `--opini-*`; jangan menulis heksa literal sehingga mode gelap dan branding admin tetap bekerja.
2. Teks sekunder minimal `--opini-soft` / `--opini-card-soft` (`--base-70`) untuk teks kecil; `--base-60` hanya untuk meta dekoratif berukuran besar (kontras `#717171` pada putih sekitar 4,8:1, tepat di atas batas AA).
3. Judul editorial memakai `--opini-serif`; elemen antarmuka (tab, tombol, meta) memakai sans bawaan Forem.
4. Kartu dan modul bebas data per pengguna (dipakai di fragment cache bersama); status per pengguna ditambahkan sisi klien.
5. Perubahan nilai token (bukan penambahan) memerlukan persetujuan karena menyentuh identitas visual (Q7).
