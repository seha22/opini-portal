# Spesifikasi Modifikasi Forem — Acuan Coding Agent
**Target Produk:** Portal Opini & Jurnalisme Warga Multi-Penulis (Nuansa Editorial & Komunitas ala Kompasiana)  
**Fondasi Sistem:** `forem/forem` (Ruby on Rails, Preact/React, PostgreSQL, Redis, Sidekiq)  
**Lingkungan Target:** VPS (2 vCPU, 12 GB RAM) dengan Coolify  

---

## 0. Prinsip Kerja untuk Coding Agent (Claude Code, Codex, Antigravity)
1. **Pahami Pola Eksisting Terlebih Dahulu:** Telusuri terlebih dahulu struktur direktori, *routing*, *controller*, *model*, *policy*, *views/partials*, dan komponen *Preact/React* pada repositori Forem sebelum membuat atau mengubah berkas.
2. **Utamakan Adaptasi atas Penulisan Ulang:** Manfaatkan fitur, *helper*, *endpoint*, dan skema data Forem yang sudah ada sebelum menambah tabel atau *endpoint* baru.
3. **Jaga Keterbacaan & Keamanan:**
   - Patuhi aturan autentikasi/otorisasi (*policy*) dan sanitasi input/HTML agar tidak membuka celah XSS atau kebocoran hak akses.
   - Hindari menaruh proses berat (*fan-out*, notifikasi massal, pemrosesan media/indeks berat) secara sinkron di dalam *request* web jika dapat didelegasikan ke *background job* (Sidekiq).
4. **Catat Perubahan:** Setiap kali menambah atau mengubah berkas, dokumentasikan jalur berkas, tujuan perubahan, dan potensi dampak ke *upstream merge* maupun *build* aset.
5. **Verifikasi Setiap Tahap:** Setelah setiap perubahan, periksa *syntax*/lint, *test* terkait (jika tersedia), serta alur tampilan/interaksi pada ukuran *desktop* dan *mobile*.

---

## 1. Daftar Kanal / Rubrik & Struktur Halaman Beranda

### 1.1 Daftar Kanal / Rubrik Utama
Tetapkan **8–10 kanal/rubrik inti** yang dipetakan ke **tag utama/terkurasi** agar navigasi utama ringkas namun mencakup beragam topik opini dan cerita warga. Pisahkan **Kanal Resmi** (muncul di navigasi/filter kanal dan halaman arsip kanal) dari **Tag Topik/Pendukung** (tag bebas/kontekstual dengan batas wajar).

| Nama Kanal | Slug / Tag | Fokus Tulisan & Karakteristik Konten |
| :--- | :--- | :--- |
| **Opini** | `opini` | Analisis, sudut pandang, dan argumen kritis atas isu terkini. |
| **Nasional & Publik** | `nasional` | Kebijakan publik, isu sosial-politik, dan dinamika masyarakat luas. |
| **Ekonomi & Bisnis** | `ekonomi` | UMKM, keuangan pribadi, tren pasar, dan dunia kerja. |
| **Teknologi & Digital** | `teknologi` | AI, media sosial, keamanan digital, gadget, dan budaya internet. |
| **Humaniora & Sosial** | `humaniora` | Keseharian, relasi sosial, pendidikan, bahasa, dan nilai kehidupan. |
| **Budaya & Gaya Hidup** | `budaya` | Seni, tradisi lokal, kuliner, hobi, dan refleksi gaya hidup. |
| **Kesehatan & Wellness** | `kesehatan` | Pengalaman perawatan, kesehatan mental, kebugaran, dan edukasi awam. |
| **Kisah & Perjalanan** | `perjalanan` | Catatan perjalanan (*travelogue*), merantau, dan cerita pengalaman personal. |
| **Hiburan & Komunitas** | `hiburan` | Ulasan film/musik/buku, pop culture, serta cerita komunitas. |

### 1.2 Struktur Halaman Beranda (*Homepage Layout*)
Susun beranda secara berlapis dengan hierarki editorial berita/opini:
1. **Header & Navigasi Kanal:**
   - Logo & nama portal, tautan kanal utama (responsif / *horizontal scroll* atau *drawer* di *mobile*), tombol **Tulis Artikel**, tombol masuk/daftar, dan pencarian.
2. **Sub-Nav / Topik Tren:**
   - Baris topik/tag yang sedang aktif atau disorot.
3. **Blok 1 — Sorotan Utama (*Hero / Headline*):**
   - Satu artikel *headline* utama (gambar besar, kanal, judul, ringkasan singkat, penulis) didampingi beberapa artikel pilihan/sorotan di sebelahnya.
4. **Blok 2 — Feed Utama & Sidebar:**
   - **Area Utama (*Feed*):** Tab/filter seperti *Terbaru*, *Terpopuler*, dan *Pilihan*, menampilkan daftar artikel beserta paginasi/*load more*.
   - **Sidebar:** Daftar **Terpopuler**, daftar **Kanal & Topik Aktif**, serta blok **Penulis Aktif / Ajakan Menulis**.
5. **Footer:**
   - Tautan *Tentang Portal*, *Pedoman Menulis & Komentar*, *Kebijakan Privasi*, kontak, dan daftar kanal.

### 1.3 Kriteria Penerimaan (Acceptance Criteria) — Bagian 1
- Daftar kanal resmi tersedia dan dapat diakses/difilter secara konsisten di navigasi serta halaman kanal/tag.
- Tata letak beranda menampilkan *headline*, *feed* artikel, dan *sidebar* tanpa tumpang tindih atau *overflow* horizontal di *desktop* maupun *mobile*.
- Memanfaatkan mekanisme *caching* yang ada agar *query* beranda tidak membebani PostgreSQL secara berlebihan.

---

## 2. Penyesuaian Tampilan Kartu Artikel & Halaman Baca Artikel

### 2.1 Kartu Artikel (*Article Card*)
Geser prioritas informasi dari gaya forum diskusi ke hierarki editorial portal opini/berita:
- **Gambar *Cover* / *Thumbnail*:** Rasio konsisten (misalnya `16:10` atau `16:9`) dengan `object-cover` dan *fallback* visual bersih jika belum ada gambar *cover*.
- **Badge Kanal & Waktu:** Label kanal utama serta waktu terbit/estimasi baca.
- **Judul Artikel:** Tegas, mudah dibaca, dibatasi jumlah barisnya (misalnya 2–3 baris) agar kartu seragam.
- **Cuplikan Singkat (*Excerpt*):** Ringkasan 1–2 kalimat untuk membantu pembaca menilai isi tulisan.
- **Footer Kartu:** Identitas penulis (avatar + nama) sebagai jangkar utama, diikuti jumlah reaksi/apresiasi dan komentar.
- **Varian Kartu:** Sesuaikan ukuran/detail antara kartu *headline* sorotan dan kartu daftar di *feed* utama.

### 2.2 Halaman Baca Artikel (*Article Detail Page*)
Fokuskan pada kenyamanan membaca esai/opini panjang (*readability*) dan keterhubungan dengan penulis:
- **Header Artikel:** Kanal/tag utama, judul utama, serta blok metadata penulis (avatar, nama, peran/*badge* jika ada, tanggal terbit, dan tombol *Follow*).
- **Gambar Utama (*Hero Image*) & *Caption*:** Lebar selaras dengan kolom baca, disertai keterangan/sumber gambar singkat jika tersedia.
- **Kolom Isi Artikel (*Body Typography*):**
  - Lebar baris nyaman untuk membaca (sekitar 65–75 karakter per baris / rentang `680px–760px` di layar lebar).
  - Ukuran huruf tubuh nyaman (sekitar `17px–19px`), jarak antarparagraf jelas, serta gaya rapi untuk *sub-heading* (`H2`/`H3`), *blockquote*, *list*, kode, dan gambar sisipan.
- **Interaksi & Berbagi:** Tombol reaksi/apresiasi dan tombol *share* (salin tautan, WhatsApp, media sosial) yang mudah dijangkau.
- **Kotak Profil Penulis (*Author Bio Card*):** Bio singkat, tautan profil, dan tulisan lain dari penulis tersebut.
- **Artikel Terkait & Kolom Komentar:** Rekomendasi artikel senada/sekanal serta kolom komentar terstruktur di bagian bawah.
- **Metadata SEO / Open Graph:** Pastikan *meta title*, *meta description*, dan gambar pratinjau terisi dengan baik untuk kebutuhan *sharing*.

### 2.3 Kriteria Penerimaan (Acceptance Criteria) — Bagian 2
- Kartu artikel menampilkan kanal, judul, cuplikan, penulis, dan metrik interaksi dengan rapi tanpa gambar terdistorsi.
- Halaman baca artikel memiliki tipografi yang nyaman dibaca, tidak terhalang elemen *fixed/sticky* di *mobile*, dan menampilkan blok penulis, reaksi, artikel terkait, serta komentar.

---

## 3. Alur Kurasi & Moderasi Artikel dan Komentar (Sebelum Buka Publik)

### 3.1 Strategi Peluncuran Bertahap
Rancang konfigurasi dan alur agar mendukung peluncuran bertahap:
1. **Fase *Invited Beta*:** Penulis awal mengisi kanal-kanal utama dan menguji seluruh alur end-to-end.
2. **Fase *Moderated / Curated Opening*:** Pendaftaran publik dibuka dengan kontrol moderasi/tinjauan pada akun baru atau konten yang terflag, serta kemampuan menandai artikel sebagai **Pilihan / Sorotan**.
3. **Graduasi Kepercayaan (*Trust Level*):** Penulis yang konsisten dan patuh aturan dapat memperoleh kelancaran penerbitan lebih tinggi dibanding akun baru atau akun dengan riwayat pelanggaran.

### 3.2 Alur Kurasi & Moderasi Artikel
Dukung alur status/tindakan yang jelas bagi penulis, kurator/moderator, dan admin:
- **Status Dasar:** *Draft* → Diajukan/Terbit (dengan opsi antrean tinjauan/moderasi bila diaktifkan untuk akun baru atau konten terflag) → Tayang / Perlu Revisi / Disembunyikan atau Dihapus.
- **Checklist Kurasi yang Didukung UI/Alur:**
  - Orisinalitas & atribusi/sumber rujukan bila mengutip data/fakta.
  - Kesesuaian kanal/rubrik dan judul dengan isi artikel (menghindari *clickbait* menyesatkan).
  - Keterbacaan dasar (paragraf tidak menumpuk tanpa jeda, *cover* layak).
  - Kepatuhan pedoman komunitas (bebas *spam*, promosi terselubung, doxing, kebencian, pelanggaran hukum).
- **Tindakan Moderasi:** Menyetujui & mempromosikan ke *Pilihan*, mengembalikan dengan catatan revisi spesifik, menyembunyikan/menurunkan konten, serta mencatat sanksi bertahap (peringatan → pembatasan sementara → penangguhan).

### 3.3 Alur Moderasi Komentar
- Tampilkan ringkasan **Pedoman Komentar** di dekat area komentar dan sediakan tombol **Laporkan (*Report*)** pada tiap komentar.
- Dukung penyaringan awal/antrean prioritas untuk komentar dari akun baru, mengandung tautan/*spam* mencurigakan, kata terlarang, atau banyak laporan.
- Sediakan tindakan moderator untuk menyembunyikan/menghapus komentar melanggar atau membatasi/mengunci diskusi pada artikel tertentu bila diperlukan.

### 3.4 Halaman Pedoman & Tata Kelola Wajib
Pastikan tersedia halaman/tautan untuk **Pedoman Komunitas & Komentar**, **Ketentuan Penggunaan**, **Kebijakan Privasi**, dan **Kontak Pengaduan**.

### 3.5 Kriteria Penerimaan (Acceptance Criteria) — Bagian 3
- Penulis dapat menyimpan *draft*, menerbitkan/mengajukan artikel, dan menerima catatan bila diminta revisi.
- Moderator/admin dapat meninjau antrean konten/laporan, menandai artikel pilihan, menyembunyikan konten/komentar melanggar, dan menegakkan hak akses sesuai peran.
- Pembaca dapat melaporkan komentar/artikel bermasalah dan membaca pedoman komunitas.

---

## 4. Penyesuaian Halaman Profil Penulis & Form Tulis Artikel

### 4.1 Halaman Profil Penulis (*Author Profile*)
Sesuaikan profil pengguna agar menonjolkan identitas kontributor opini dan arsip tulisannya:
- **Header Profil:** Avatar besar, nama lengkap/nama pena, tombol *Follow* & *Bagikan*, *username*, tanggal bergabung, peran/kota singkat (jika ada), bio fokus penulisan, dan statistik ringkas (jumlah artikel, pengikut, reaksi/apresiasi).
- **Tab Konten:** Pisahkan tampilan ke dalam tab yang rapi seperti **Artikel Terbit**, **Pilihan / Sorotan**, dan **Tentang Penulis**.
- **Daftar Tulisan:** Gunakan kartu artikel yang konsisten dengan *feed* portal agar pembaca mudah menelusuri karya penulis.

### 4.2 Form Tulis Artikel (*Article Editor Form*)
Rancang alur penulisan yang terarah dan minim friksi untuk kontributor warga:
- **Top Bar Editor:** Indikator status *draft* (termasuk *auto-save* bila tersedia/diimplementasikan), tombol **Simpan Draft**, **Pratinjau (*Preview*)**, dan **Terbitkan / Ajukan**.
- **Area Utama Penulisan:**
  - Unggah **Gambar Utama / Cover** (dengan panduan rasio seperti `16:10` atau `16:9`) + *field* **Keterangan / Sumber Gambar**.
  - **Judul Artikel** yang jelas.
  - **Ringkasan / Lead Singkat** (opsional, membantu *excerpt* kartu dan *meta description*).
  - **Editor Konten** dengan format dasar (*heading* `H2`/`H3`, *bold*, *italic*, *blockquote*, *list*, tautan, gambar) dan *microcopy* edukatif (misalnya anjuran menyertakan sumber data/kutipan).
- **Panel Pengaturan Publikasi:**
  - Pemilihan **Kanal / Rubrik Utama** yang jelas.
  - Pengaturan **Tag Topik Tambahan** (dibatasi jumlahnya agar tetap rapi, misalnya maksimal 3–4 tag).
  - Catatan singkat untuk kurator/moderator (opsional saat pengiriman).

### 4.3 Kriteria Penerimaan (Acceptance Criteria) — Bagian 4
- Halaman profil penulis menampilkan bio, statistik ringkas, tombol ikuti, tab konten, dan daftar artikel miliknya dengan rapi.
- Form tulis artikel memungkinkan pengguna mengunggah *cover* + keterangan/sumber, memilih kanal utama, mengatur tag, menyimpan *draft*, melihat pratinjau, dan menerbitkan artikel dengan validasi yang jelas.

---

## 5. Catatan Implementasi & Operasional (Coolify / VPS)
- **Penyimpanan Media:** Arahkan unggahan gambar *cover*, avatar, dan media ke *object storage* (S3-compatible) agar aman saat *rebuild*/*redeploy* kontainer.
- **Konkurensi & Memori:** Sesuaikan jumlah *worker*/*thread* web dan Sidekiq dengan kapasitas 2 vCPU / 12 GB RAM agar *build* dan *background job* berjalan stabil tanpa kehabisan memori.
- **Lisensi:** Perhatikan ketentuan lisensi **AGPL-3.0** dari `forem/forem` pada setiap perubahan maupun distribusi/penggunaan layanan.

---

## 6. Instruksi Eksekusi Cepat untuk Agent
Saat diminta mengerjakan salah satu bagian (1–4), ikuti urutan ini:
1. Sebutkan bagian mana dari dokumen ini yang sedang dikerjakan.
2. Cari dan baca berkas-berkas relevan di repositori Forem terlebih dahulu.
3. Buat rencana perubahan singkat sebelum mengedit kode.
4. Terapkan perubahan secara terukur sesuai kriteria penerimaan (*acceptance criteria*) bagian tersebut.
5. Ringkas berkas yang diubah dan hal yang perlu diverifikasi secara manual/otomatis.