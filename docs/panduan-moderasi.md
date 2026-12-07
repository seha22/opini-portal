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

## Peninjauan pra-terbit (F7)

Saat flag `opini_review` aktif, ajuan tulisan dari penulis yang masih wajib ditinjau tetap berupa draf. Editor menampilkan status, masukan Tim kurasi, dan riwayat putaran. Penulis dapat menyunting tulisan saat menunggu atau menarik ajuan. Seusai perbaikan, pilih **Ajukan ulang** untuk memulai putaran berikutnya.

Buka **Antrean Tinjauan** dari `/mod` atau langsung di `/mod/tinjauan`. Admin, super admin, dan super moderator dapat meninjau semua kanal, termasuk tulisan tanpa kanal. Moderator kanal resmi dapat meninjau tulisan yang memiliki setidaknya satu kanal yang ditugaskan kepadanya. Penulis dan rekan penulis tidak dapat meninjau tulisan sendiri. Peran `trusted` atau `opini_trusted_writer` saja tidak memberi akses tinjauan.

Tab **Menunggu** mengurutkan ajuan tertua di atas. Target tinjauan 48 jam sejak ajuan masuk atau diajukan ulang. Baris berwarna kuning setelah 24 jam dan merah setelah 48 jam. Peninjau tetap perlu memberi keputusan secara manual. Jika penulis menyunting tulisan setelah detail dibuka, muat ulang detail dan baca versi terbaru sebelum memutuskan.

- Pilih **Terbitkan** jika naskah memenuhi checklist kurasi. Centang **Jadikan Pilihan** jika naskah layak masuk kurasi beranda. Jadwal yang masih berlaku tetap digunakan saat persetujuan. Di editor v2, penulis juga dapat memilih jadwal baru setelah tulisan dikembalikan ke draf. Jika jadwal baru itu sudah lewat saat disetujui, tulisan langsung terbit.
- Pilih **Perlu revisi** untuk masalah yang dapat diperbaiki. Pilih setidaknya satu alasan dan tulis catatan untuk penulis sepanjang minimal 20 karakter. Pada putaran ketiga, evaluasi apakah tulisan masih dapat diperbaiki atau perlu dibahas dengan admin.
- Pilih **Tolak** untuk pelanggaran jelas seperti spam, doxing, ujaran kebencian, atau duplikasi berulang. Pilih alasan, jelaskan keputusan dalam catatan minimal 20 karakter, lalu konfirmasi. Penolakan bersifat final untuk tulisan tersebut.

Pilihan alasan mencakup kekurangan sumber, orisinalitas, judul menyesatkan, kanal yang keliru, keterbacaan, cover yang tidak layak, promosi terselubung, pelanggaran pedoman, tulisan terlalu pendek, dan alasan lainnya. Tuliskan langkah yang bisa diambil penulis di catatan untuk penulis. Simpan pembahasan antarpeninjau di catatan internal. Penulis menerima keputusan atas nama **Tim kurasi** melalui notifikasi dan, untuk alamat terkonfirmasi, surel.

Penulis lulus otomatis setelah **3 tulisan disetujui**, tanpa penolakan dalam 90 hari, dengan usia akun minimal 24 jam dan tanpa sanksi pemblokir graduasi. Peran **Penulis Lulus Tinjauan** (`opini_trusted_writer`) melewati tinjauan untuk ajuan baru selama penulis tetap memenuhi aturan pengecualian. Admin, super admin, atau super moderator dapat memberi atau mencabut peran ini di detail tinjauan.

Pengelola lingkungan dapat memakai task berikut. Saat mengaktifkan fitur untuk pertama kali, jalankan `grandfather[1]` sebelum `enable` untuk memberi peran lulus kepada penulis lama yang sudah memiliki setidaknya satu artikel opini terbit.

```bash
bin/rails opini:review:status
bin/rails 'opini:review:grandfather[1]'
bin/rails opini:review:enable
bin/rails 'opini:review:trust[username]'
bin/rails 'opini:review:untrust[username]'
bin/rails opini:review:disable
```

Flag mati secara bawaan. `OPINI_REVIEW_ENABLED=false` berfungsi sebagai sakelar darurat sekalipun flag aktif. Saat fitur dimatikan, halaman antrean mengembalikan 404 dan editor kembali ke alur terbit biasa.

### Dilaporkan

Tab **Dilaporkan** di `/mod/tinjauan` mengurutkan artikel yang sudah tayang berdasarkan jumlah sinyal. Sinyal berasal dari laporan pelanggaran yang masih terbuka dan penandaan negatif (`vomit`) yang valid atau dikonfirmasi dalam 30 hari terakhir. Cakupan kanal dan aturan konflik kepentingan sama dengan tab Menunggu. Buka judul artikel untuk membaca tulisan dan memilih keputusan.

- **Tandai sudah ditinjau** mencatat keputusan di tab Riwayat. Status artikel dan laporan Forem tetap seperti semula. Artikel muncul lagi bila ada sinyal baru.
- **Kembalikan ke draf dengan catatan** mewajibkan templat alasan dan catatan minimal 20 karakter. Tulisan turun dari publikasi, masuk status **Perlu revisi**, dan penulis menerima notifikasi serta surel bila alamatnya terkonfirmasi. Admin, super admin, dan super moderator dapat mencabut status lulus penulis pada tindakan yang sama. Penulis dapat memperbaiki tulisan dan mengajukannya kembali.
- Gunakan **Moderation → Reports** untuk melihat pesan pelapor dan mengubah status laporan Forem sesuai izin.

### Ringkasan harian

Sidekiq mengantrekan ringkasan setiap pukul **08.00 WIB** untuk admin, super admin, super moderator, dan moderator kanal resmi yang mempunyai setidaknya satu ajuan menunggu dalam cakupannya serta alamat surel terkonfirmasi. Surel memuat jumlah ajuan menunggu, jumlah ajuan yang melewati 48 jam, sepuluh ajuan tertua beserta usia dan tautannya, serta jumlah artikel di tab Dilaporkan.

Jika Sidekiq Cron tidak dijalankan, jadwalkan `bin/rails opini:review:digest` di Coolify pada 08.00 WIB (01.00 UTC). Task mengantrekan surel satu kali. Pilih salah satu penjadwal agar ringkasan tidak dikirim dua kali.

### Status tinjauan di API

Saat `opini_review` aktif, `GET /api/articles/me` dan varian `/published`, `/unpublished`, serta `/all` menyertakan kolom string `review_status` pada setiap artikel milik akun pemegang kunci API. Nilainya adalah `draf`, `menunggu_tinjauan`, `perlu_revisi`, `ditolak`, `terbit`, atau `terjadwal`. Saat flag mati, kolom ini absen. `/me/all` mencakup tulisan terjadwal.

## Pemetaan spesifikasi bagian 3

| Kebutuhan | Dukungan Forem dan F5 | Lokasi dan akses |
| --- | --- | --- |
| Beta undangan dan graduasi kepercayaan (§3.1) | Mode undangan tersedia. F7 memberi peran `opini_trusted_writer` setelah penulis memenuhi syarat graduasi. | Admin → Config → Authentication, detail tinjauan, dan Admin → Users. |
| Draf, terbit, catatan revisi, persetujuan (§3.2, §3.5) | F7 menyediakan antrean pra-terbit, persetujuan, status Perlu revisi, dan penolakan. | Penulis di editor dan dasbor. Peninjau yang berwenang di `/mod/tinjauan`. |
| Checklist dan catatan kurator (§3.2) | Peninjau memakai checklist secara manual dan dapat membaca catatan privat di detail tinjauan. | Penulis di editor. Peninjau yang berwenang di detail tinjauan. Admin juga dapat membuka Content Manager. |
| Pusat Moderasi dan laporan pembaca (§3.2, §3.5) | **Penuh.** `/mod` menyediakan kotak masuk artikel dan filter anggota. `FeedbackMessage` menyimpan laporan dengan kategori dan status. Penandaan moderator tercatat terpisah sebagai reaksi. | Pembaca memakai **Laporkan Pelanggaran** pada artikel/komentar atau `/report-abuse`. Trusted di `/mod`. Admin yang berwenang di **Moderation → Reports**. |
| Pilihan dan penyesuaian tag (§3.2, §3.5) | **Penuh.** `featured` mengisi tab Pilihan dan kandidat hero. Tag adjustment memakai tag, alasan, dan izin bawaan. | Panel moderator dan Content Manager. Admin/super moderator untuk Pilihan, moderator tag atau peran yang berwenang untuk penyesuaian tag. |
| Menurunkan atau menghapus artikel dan Content Manager (§3.2, §3.5) | Forem menyediakan pembatalan terbit, penandaan spam (`marked_as_spam_at`), dan aksi hapus sesuai policy. Aksi F7 **Kembalikan ke draf dengan catatan** memberi pemberitahuan ke penulis. | Panel admin/super moderator untuk membatalkan terbit atau menandai spam. Content Manager bagi admin yang berwenang. |
| Sanksi bertahap (§3.2) | **Sebagian.** Forem menyimpan status dan catatan admin. Penanganan serta jadwal pemulihan dilakukan manual. | Admin → Users. Admin/super moderator memiliki aksi status akun yang diizinkan policy. |
| Pedoman dan pelaporan komentar (§3.3) | **Penuh.** Ringkasan F5 aktif saat `opini_article` menyala. Menu komentar membuka formulir laporan yang sama. | Halaman baca dan `/report-abuse`, untuk pembaca. |
| Penyaringan komentar dan prioritas (§3.3) | **Sebagian.** `RateLimitChecker` membatasi frekuensi akun baru. `Comment` menurunkan skor untuk kata pemicu. `Spam::Handler` memeriksa pola banjir komentar, tautan, dan spam. Antrean khusus komentar berdasarkan umur akun, tautan, atau jumlah laporan **tidak tersedia**. | Admin → Config → Rate Limit untuk setelan yang ditampilkan. Peninjauan manual di Reports. |
| Sembunyikan/hapus komentar dan kunci diskusi (§3.3) | **Sebagian.** Penulis artikel dan (flag `opini_channel_mod` aktif) moderator kanal artikel itu dapat menyembunyikan komentar dan mengunci diskusi. Admin dapat menghapus komentar. Hapus komentar oleh moderator kanal **tidak tersedia**. | Menu komentar, panel tindakan moderator, halaman `/mod` komentar, dan Kelola Artikel. |
| Halaman tata kelola (§3.4, §3.5) | **Penuh untuk akses.** Pages dan Navigation Links dibuat lewat `opini:setup`. Isi masih DRAFT. | Footer, tautan di area komentar, serta Admin → Customization → Pages / Navigation Links. |

`opini:setup` menambahkan tautan footer **Laporkan Pelanggaran** bila belum ada. Setelan undangan, status akun baru, batas komentar, kata pemicu, dan konfigurasi surel dilaporkan untuk ditinjau pemilik portal.
