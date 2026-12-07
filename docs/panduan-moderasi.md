# Panduan moderasi dan kurasi

Panduan ini untuk admin dan kurator selama beta undangan. Kebijakan portal masih berstatus DRAFT di [Pedoman Komunitas & Komentar](/code-of-conduct), [Ketentuan Penggunaan](/terms), [Kebijakan Privasi](/privacy), dan [Kontak Pengaduan](/contact).

## Peran

- **Trusted** (`trusted`) membuka Pusat Moderasi di `/mod` dan aksi penilaian seperti memberi suara atau menandai konten untuk admin. Admin menetapkannya di **Admin → Users → pengguna → Overview → Roles**.
- **Tag Moderator** (`tag_moderator`) menangani penyesuaian tag yang ditugaskan. Untuk kanal resmi pada artikel, peran ini juga memberi akses baca ke catatan kurator melalui panel tindakan, serta (flag `opini_channel_mod`) wewenang menyembunyikan komentar dan mengunci diskusi di kanalnya. Pemberian peran lewat Forem menyertakan `trusted` bagi pengguna yang memenuhi syarat.
- **Super Moderator** (`super_moderator`) dapat menandai Pilihan, menurunkan artikel, menandai spam, dan menjalankan aksi akun yang diizinkan panel. Super admin menetapkan peran ini lewat **Roles**. Forem memakai `super_moderator` untuk kewenangan tersebut.
- **Admin** (`admin`, `super_admin`) menangani laporan, Content Manager, dan penetapan peran. Forem juga mengizinkan admin sumber daya tertentu masuk ke halaman admin sumber daya yang ditugaskan. Berikan peran sesuai kebutuhan tugas.

## Alur harian

1. Buka **Pusat Moderasi** (`/mod`). Tinjau kotak masuk dan tulisan terbaru. Gunakan filter anggota baru dan tag untuk memprioritaskan pemeriksaan. Admin membuka **Admin → Moderation → Reports** (`/admin/moderation/reports`) untuk membaca laporan pembaca, meninjau penandaan moderator, menambahkan catatan, dan mengubah status laporan.
2. Buka artikel dan pilih panel tindakan moderator. Periksa sumber dan atribusi, kesesuaian kanal serta judul, keterbacaan dan kelayakan cover, lalu kepatuhan pada pedoman. Catatan penulis untuk kurator tersedia dalam mode baca di `/:username/:slug/actions_panel` dan `/:username/:slug/mod` untuk admin, super moderator, serta moderator kanal resmi yang ada pada artikel. Admin juga dapat membacanya di **Content Manager → Articles → detail artikel**. Penulis melihat catatannya sendiri di editor.
3. Untuk koreksi kanal, pilih **Sesuaikan Tag**, tambahkan atau hapus tag yang diizinkan, lalu tulis alasannya. Peran tag moderator hanya boleh mengubah tag yang ditugaskan kepadanya. Maksimum empat tag tetap berlaku.
4. Untuk kurasi beranda, di panel moderator pilih **Jadikan Pilihan** pada artikel terbit, atau gunakan kontrol `featured` di detail artikel Content Manager. Beranda editorial memasukkan artikel tersebut ke tab **Pilihan**. Hero mengutamakan Pilihan terbaru dengan cover untuk headline, lalu mengisi sorotan dari Pilihan berikutnya. Hero dan feed dapat memerlukan beberapa menit untuk memuat perubahan. Cabut tanda lewat kontrol yang sama.
5. Untuk artikel yang harus diturunkan, gunakan **Batalkan penerbitan**. Untuk spam gunakan **Tandai sebagai spam**. Pembatalan penerbitan mengembalikan artikel ke keadaan tidak terbit. Penulis yang masih berwenang bisa menerbitkannya kembali. Penghapusan memakai aksi **Hapus** yang tersedia bagi penulis atau admin yang berwenang. Catat alasan dan hubungi penulis lewat jalur yang disepakati.
6. Penulis artikel dapat menyembunyikan atau memulihkan komentar lewat menu komentar, dengan pengecualian komentar akun staf. Admin dapat menghapus komentar dari halaman moderasi komentar (`/mod` pada URL komentar). Untuk menghentikan balasan baru, buka **Kelola Artikel → Kunci diskusi**, isi alasan yang boleh dibaca pembaca, dan simpan catatan internal jika diperlukan. Aksi kunci tersedia bagi penulis atau admin yang berwenang, dan bagi moderator kanal pada artikel kanalnya (lihat bagian berikut).

## Moderator kanal: sembunyikan komentar dan kunci diskusi

Fitur ini dikendalikan flag **`opini_channel_mod`** (Admin → Feature Flags). Flag mati = perilaku Forem bawaan sepenuhnya: hanya penulis yang dapat menyembunyikan komentar, dan hanya penulis atau admin yang dapat mengunci diskusi.

Saat flag menyala, **Tag Moderator** sebuah kanal resmi boleh:

- menyembunyikan dan memunculkan kembali komentar lewat menu komentar (kecuali komentar akun staf, yang tetap tidak dapat disembunyikan);
- mengunci dan membuka kunci diskusi lewat bagian **Diskusi** di panel tindakan moderator (`/:username/:slug/actions_panel`). Tautannya membuka halaman konfirmasi bawaan. Setelah aksi, moderator diarahkan ke artikel (bukan **Kelola Artikel**, yang hanya untuk penulis dan admin). Penulis dan admin tetap diarahkan ke **Kelola Artikel**.

Aturan kanal:

- Wewenang hanya berlaku pada artikel di **kanal milik moderator**. Moderator cukup memegang peran untuk **salah satu** tag kanal resmi yang terpasang pada artikel. Aturan ini sama dengan akses catatan kurator.
- Artikel tanpa tag kanal resmi tidak dapat dimoderasi lewat jalur ini. Moderator tag non-kanal tidak mendapat wewenang ini.
- Peran `trusted` saja tidak cukup. Moderator kanal lain, penulis lain, dan pengguna biasa tidak berwenang.
- Peran diperiksa langsung di database: pencabutan peran tag moderator langsung menghapus wewenang. Akun yang ditangguhkan atau ditandai spam kehilangan wewenang.
- Server selalu memeriksa izin. Menu komentar hanya menampilkan item sembunyikan berdasarkan peran di browser (kosmetik); markup menu komentar dapat tertunda sampai cache komentar diperbarui setelah flag atau tag artikel berubah.

Pemberian peran: Admin → Users → pengguna → **Tag Moderation**, atau `bin/rails 'opini:moderators[username,nasional]'` (lihat bagian sanksi di bawah). Pencabutan: tambahkan argumen `hapus`.

Menonaktifkan: matikan flag `opini_channel_mod` di Admin → Feature Flags. `opini:setup` menyalakan flag hanya bila belum pernah ada, sehingga pilihan admin tidak ditimpa. Set `OPINI_CHANNEL_MOD_ENABLED=false` pada lingkungan agar setup tidak membuat flag.

## Sanksi dan moderator kanal

Di **Admin → Users → pengguna → Roles**, catat alasan dan tanggal evaluasi saat menetapkan status. Tindakan tertentu menghapus hak istimewa moderator. Periksa kembali peran saat memulihkan akun.

1. **Peringatan** memakai `warned`. Hubungi pengguna dan sampaikan tindakan perbaikannya. Status itu sendiri tidak mengirim peringatan otomatis.
2. **Pembatasan** memakai `comment_suspended` bila komentar baru harus diblokir. Status `limited` dipakai Forem untuk mengecualikan kiriman akun itu dari notifikasi peninjauan ke moderator. Penetapan `limited` juga mencabut hak istimewa melalui alur Admin Users.
3. **Penangguhan** memakai `suspended` untuk memblokir penulisan dan komentar. Dasbor akun menampilkan pemberitahuan dan jalur banding. Setelah peninjauan, gunakan **Good standing** sesuai keputusan admin. Jadwalkan peninjauan secara manual.

Untuk **Tag Moderator**, buka **Admin → Users → pengguna → Overview → Tag Moderation**, masukkan slug resmi seperti `nasional`, lalu pilih **Create tag mod role**. Cabut penugasan dari daftar tag di bagian yang sama. Pengelola lingkungan bisa menjalankan perintah berikut untuk satu pengguna dan satu kanal.

```bash
bin/rails 'opini:moderators[username,nasional]'
bin/rails 'opini:moderators[username,nasional,hapus]'
```

Task dapat diulang. Pemberian peran mengikuti layanan Forem dan dapat memicu email peran. Pencabutan hanya menghapus penugasan tag tersebut. Tinjau peran `trusted` secara terpisah.

## Pemetaan spesifikasi bagian 3

| Kebutuhan | Dukungan Forem dan F5 | Lokasi dan akses |
| --- | --- | --- |
| Beta undangan dan graduasi kepercayaan (§3.1) | **Sebagian.** Mode undangan tersedia. `trusted` memberi kewenangan moderasi, sementara alur graduasi penerbitan masuk F7. | Admin → Config → Authentication dan Admin → Users. |
| Draft, terbit, catatan revisi, persetujuan (§3.2, §3.5) | **Sebagian.** Editor menyimpan draft dan menerbitkan. Persetujuan tag tertentu tersedia, sedangkan antrean pra-terbit dan status Perlu Revisi masuk F7. | Penulis di editor. Admin dan tag moderator yang memenuhi syarat di halaman moderasi untuk persetujuan tag. |
| Checklist dan catatan kurator (§3.2) | **Sebagian.** Checklist dijalankan manual. F5 menampilkan catatan privat di panel dan halaman moderasi. | Penulis di editor. Admin di Content Manager, admin/super moderator/moderator kanal yang berwenang di halaman moderasi. |
| Pusat Moderasi dan laporan pembaca (§3.2, §3.5) | **Penuh.** `/mod` menyediakan kotak masuk artikel dan filter anggota. `FeedbackMessage` menyimpan laporan dengan kategori dan status. Penandaan moderator tercatat terpisah sebagai reaksi. | Pembaca memakai **Laporkan Pelanggaran** pada artikel/komentar atau `/report-abuse`. Trusted di `/mod`. Admin yang berwenang di **Moderation → Reports**. |
| Pilihan dan penyesuaian tag (§3.2, §3.5) | **Penuh.** `featured` mengisi tab Pilihan dan kandidat hero. Tag adjustment memakai tag, alasan, dan izin bawaan. | Panel moderator dan Content Manager. Admin/super moderator untuk Pilihan, moderator tag atau peran yang berwenang untuk penyesuaian tag. |
| Menurunkan atau menghapus artikel dan Content Manager (§3.2, §3.5) | **Penuh.** Ada pembatalan terbit dan penandaan spam (`marked_as_spam_at`), serta aksi hapus sesuai policy. Pemberitahuan otomatis ke penulis untuk aksi tersebut **tidak tersedia**. | Panel admin/super moderator untuk membatalkan terbit atau menandai spam. Content Manager bagi admin yang berwenang. |
| Sanksi bertahap (§3.2) | **Sebagian.** Forem menyimpan status dan catatan admin. Penanganan serta jadwal pemulihan dilakukan manual. | Admin → Users. Admin/super moderator memiliki aksi status akun yang diizinkan policy. |
| Pedoman dan pelaporan komentar (§3.3) | **Penuh.** Ringkasan F5 aktif saat `opini_article` menyala. Menu komentar membuka formulir laporan yang sama. | Halaman baca dan `/report-abuse`, untuk pembaca. |
| Penyaringan komentar dan prioritas (§3.3) | **Sebagian.** `RateLimitChecker` membatasi frekuensi akun baru. `Comment` menurunkan skor untuk kata pemicu. `Spam::Handler` memeriksa pola banjir komentar, tautan, dan spam. Antrean khusus komentar berdasarkan umur akun, tautan, atau jumlah laporan **tidak tersedia**. | Admin → Config → Rate Limit untuk setelan yang ditampilkan. Peninjauan manual di Reports. |
| Sembunyikan/hapus komentar dan kunci diskusi (§3.3) | **Sebagian.** Penulis artikel dan (flag `opini_channel_mod` aktif) moderator kanal artikel itu dapat menyembunyikan komentar dan mengunci diskusi. Admin dapat menghapus komentar. Hapus komentar oleh moderator kanal **tidak tersedia**. | Menu komentar, panel tindakan moderator, halaman `/mod` komentar, dan Kelola Artikel. |
| Halaman tata kelola (§3.4, §3.5) | **Penuh untuk akses.** Pages dan Navigation Links dibuat lewat `opini:setup`. Isi masih DRAFT. | Footer, tautan di area komentar, serta Admin → Customization → Pages / Navigation Links. |

`opini:setup` menambahkan tautan footer **Laporkan Pelanggaran** bila belum ada. Setelan undangan, status akun baru, batas komentar, kata pemicu, dan konfigurasi surel dilaporkan untuk ditinjau pemilik portal.
