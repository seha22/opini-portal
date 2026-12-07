# Analisis perbandingan DikabarinAja dan Kompasiana

Ditulis 7 Desember 2026 (WIB). Acuan produk: portal opini DikabarinAja (fork Forem, branch `staging`, staging [https://opini-staging.168.110.210.173.sslip.io](https://opini-staging.168.110.210.173.sslip.io)). Acuan pembanding: Kompasiana ([https://www.kompasiana.com/](https://www.kompasiana.com/)), dari sumber publik yang berhasil diakses. Usulan fase di dokumen ini **belum disetujui** dan tidak boleh dikerjakan sebelum pemilik portal memilihnya.

Prinsip yang dipakai: utamakan fitur bawaan Forem, konfigurasi, dan i18n; ubah kode inti seminimal mungkin; jangan meniru fitur yang justru merugikan penulis atau pembaca (misalnya memotong artikel menjadi banyak halaman hanya untuk menjual Premium).

## 1. Ringkasan

Kompasiana adalah platform blog warga milik KG Media (sejak 22 Oktober 2008) dengan skala yang jauh di atas staging DikabarinAja. Di halaman resmi Tentang Kompasiana, statistik 2024 yang tercantum adalah 5.246.850 anggota, 3.307.962 konten, sekitar 1.200 konten per hari, 19.299.145 page view per bulan, dan 7.680.034 pengunjung per bulan. Yang membuatnya terasa "portal opini", bukan sekadar blog, terutama hierarki kurasi (Pilihan lalu Artikel Utama/Headline), nilai dari pembaca, Topik Pilihan, verifikasi penulis, program apresiasi (K-Rewards), serta kegiatan komunitas (event, kompetisi, Nangkring).

DikabarinAja sudah punya fondasi yang mirip untuk hal dasar: kanal, beranda editorial, kartu dan halaman baca, profil penulis, editor rich, laporan pelanggaran, moderator kanal, reaksi, follow, komentar, dan notifikasi dalam aplikasi. Yang masih jauh bukan "bisa menulis dan membaca", melainkan lapisan kurasi, sinyal kualitas, program editorial, dan (jika diinginkan) apresiasi penulis.

Lima kesenjangan terbesar, menurut dampak pada pengalaman penulis dan pembaca:

1. **Label kurasi berlapis** yang terlihat di beranda dan kartu (Pilihan vs Artikel Utama/Headline, plus pengangkatan artikel lawas).
2. **Nilai atau rating bermakna dari pembaca** (di Kompasiana disebut vote/nilai; di DikabarinAja masih reaksi bawaan seperti Like dan Unicorn).
3. **Topik Pilihan dan program editorial berkala** yang mengarahkan penulis ke isu yang sedang relevan.
4. **Identitas penulis terpercaya** (centang biru dan kriteria publik).
5. **Program apresiasi penulis (K-Rewards)** beserta pembayaran. Ini kesenjangan bisnis terbesar, tetapi **tidak dianjurkan ditiru dulu** karena butuh keputusan produk, payment gateway, dan pengendalian kecurangan.

Tiga ide pembeda yang paling kuat untuk portal opini Indonesia, tanpa harus menyalin Kompasiana:

1. Label **Opini vs Fakta** plus kewajiban sumber untuk klaim faktual.
2. **Kurasi yang transparan** (lanjutan F7: antrean pra-terbit, status Perlu Revisi, dan catatan yang mendidik), sebagai lawan dari mengejar headline yang aturannya terasa kabur.
3. **Tanggapan dan debat terstruktur** (menulis opini penyeimbang yang tertaut ke artikel asal).

Urutan kerja yang diusulkan: selesaikan sisa F6 (SMTP Brevo) dan **F7** (antrean pra-terbit + Perlu Revisi), baru F8 kurasi terlihat, F9 reaksi bermakna, F10 program editorial, F11 lencana penulis, F12 pembeda kualitas. Monetisasi hanya dibuka setelah keputusan eksplisit.

## 2. Inventaris DikabarinAja (sudah ada)

Sumber: `docs/spesifikasi-modifikasi.md`, `docs/rencana.md`, `docs/HANDOFF.md`, dan fitur bawaan Forem di repo.

### 2.1 Sudah dikerjakan di fork (F1 sampai F6)

- **F1.** Sembilan kanal resmi sebagai tag terkurasi (`opini`, `nasional`, `ekonomi`, `teknologi`, `humaniora`, `budaya`, `kesehatan`, `perjalanan`, `hiburan`), navigasi kanal, locale Indonesia, batas 4 tag, halaman tata kelola (masih DRAFT).
- **F2.** Beranda editorial: navigasi kanal, topik tren, hero (kartu besar), feed Terbaru / Terpopuler / Pilihan, sidebar, footer.
- **F3.** Kartu artikel bergaya berita, halaman baca nyaman, share WhatsApp dan salin tautan, kotak penulis, artikel terkait, reaksi, komentar, Open Graph.
- **F4.** Profil penulis (tab Terbit / Pilihan / Tentang), editor rich v2 dipaksa, cover plus keterangan/sumber, lead, kanal wajib saat terbit, catatan untuk kurator, draf dan pratinjau. Auto-save server, lencana, dan artikel tersemat di profil belum dipakai.
- **F5 / F5b.** Laporan pelanggaran, menandai Pilihan (`featured` Forem), pedoman di area komentar, moderator kanal boleh menyembunyikan komentar dan mengunci diskusi di kanalnya sendiri.
- **F6 (sebagian).** Staging HTTPS, backup harian Postgres ke R2 (retensi 14 hari, pemulihan sudah diuji), unggah gambar ke R2 sudah teruji. SMTP Brevo masih menunggu alamat pengirim yang terverifikasi. URL publik R2 untuk produksi menunggu domain.

**F7** sudah direncanakan, belum dikerjakan: antrean tinjauan pra-terbit dan status Perlu Revisi, plus graduasi kepercayaan.

### 2.2 Fitur bawaan Forem yang relevan (tersedia, sebagian belum diaktifkan)

| Fitur Forem | Kegunaan untuk portal opini | Status pakai di DikabarinAja |
| :--- | :--- | :--- |
| Reactions (`config/reactions.yml`: like, unicorn, exploding_head, raised_hands, fire; plus reading list) | Apresiasi pembaca; bisa dilokalkan atau dipetakan ke nilai Indonesia | Aktif, masih berlabel bawaan |
| Bookmarks / reading list | Simpan bacaan | Aktif (bawaan) |
| Follow pengguna dan tag, notifikasi dalam aplikasi | Lini masa dan jejaring | Aktif |
| Notifikasi email, email digest | Kabar komentar, follow, digest | Menunggu SMTP |
| `Article#featured` | Label Pilihan / sorotan | Dipakai di F2, F4, F5 |
| Badges dan pencapaian | Lencana penulis terpercaya atau kontributor | Tersedia, belum ditampilkan di profil opini |
| Artikel tersemat (pinned) | Sorotan di profil | Tersedia, belum dipakai di profil opini |
| Series | Tulisan bersambung | Ada di opsi lanjutan editor (masih berbahasa Inggris) |
| Jadwal terbit, URL kanonis | Penjadwalan dan atribusi | Ada di opsi lanjutan editor |
| Co-author invitations | Tulisan kolaboratif | Tersedia, belum diangkat sebagai fitur portal |
| Organizations | Lembaga, redaksi, atau komunitas kota | Tersedia, belum dipakai |
| Campaign (`Settings::Campaign`, featured tags, widget sidebar) | Topik Pilihan / tema edisi | Tersedia, belum dikonfigurasi |
| Events (tipe meetup, challenge, conference, live stream) | Nangkring, kompetisi, diskusi | Tersedia, belum dipakai |
| Listings + credits | Papan kegiatan atau jasa komunitas | Tersedia, belum dikonfigurasi |
| Billboards | Iklan atau pengumuman | Tersedia, belum dikonfigurasi |
| Podcasts | Audio/episode | Tersedia, belum dipakai |
| Dasbor analitik penulis (views, reaksi, komentar) | Performa tulisan | Aktif (tampilan masih umum Forem) |
| Pages, Navigation Links, HTML variants | Halaman bantuan, program, banner | Pages tata kelola sudah ada (DRAFT) |
| Peran admin, moderator, trusted, tag moderator | Kurasi dan moderasi | Dipakai, diperluas di F5b |
| Login sosial (Google dan sejenisnya), mode undangan, batas laju | Pendaftaran dan anti-spam | Email sudah dinyalakan di staging; Google belum dikonfigurasi |
| Chat atau pesan pribadi antar pengguna | Setara Percakapan Kompasiana | **Tidak tersedia** di model Forem saat ini (tidak ada model chat) |

## 3. Temuan riset Kompasiana

Sumber utama: FAQ resmi, halaman K-Rewards, Tentang Kompasiana, halaman Premium, pengumuman resmi kategori (9 Februari 2026), mediakit iklan, dan halaman event (ringkasan pencarian; unduhan langsung `event.kompasiana.com` gagal). Artikel pengguna dipakai hanya sebagai pelengkap dan ditandai.

### 3.1 Identitas dan skala

Kompasiana adalah platform blog dan publikasi daring milik PT Kompas Cyber Media, dibuka ke publik pada 2009, slogan "Beyond Blogging" sejak 2017. Konten (artikel, foto, video, komentar) dibuat pengguna yang disebut Kompasianer. Siapa pun, perorangan atau lembaga, boleh mendaftar. Pendaftaran resmi: Google Sign-In atau isi manual (email, nomor handphone, username yang tidak bisa diubah). Konten **langsung tayang**, lalu pengelola memoderasi setelah terbit (FAQ: menunggu hingga 10 menit untuk muncul di aliran profil). Ada batas satu artikel per jam untuk mencegah spam.

### 3.2 Kurasi editorial

Dari FAQ resmi:

- **Pilihan (highlight):** tulisan terbaru yang layak direkomendasikan di halaman depan, menampung hingga 40 konten. Kriteria yang disebut: komprehensif, aktual dan faktual, kebaruan; khusus fiksi: inspiratif dan berlatar sosio-kultural. Sejak 1 Oktober 2019, konten Kompasianer terverifikasi otomatis mendapat predikat Pilihan.
- **Headline / Artikel Utama:** artikel terbaik yang dipilih moderator, ditempatkan di widget atas situs, 9 slot. Dipilih dari deretan Pilihan. FAQ menyebut prioritas "keunggulan" dan gaya bertutur, tetapi **daftar kriteria rinci tidak tampil utuh** pada unduhan halaman FAQ (bagian itu putus di markup). Bila perlu, judul atau penggalan paragraf bisa disunting seperlunya.
- **Featured Article:** artikel lawas yang diangkat kembali karena dianggap aktual dan relevan.
- **Terbaru:** aliran konten yang baru ditayangkan.
- **Nilai Tertinggi:** lima artikel dengan vote tertinggi selama 12 jam masa tayang.
- **Terpopuler:** lima artikel dengan vote dan jumlah pembaca tertinggi selama 12 jam.
- **Tren Pekan Ini:** artikel yang meraih pencarian paling banyak di Google dalam sepekan terakhir.
- **Topik Pilihan:** ajakan kepada penulis untuk membuat konten sesuai topik yang diangkat pengelola. Artikel pengguna (2021) menyebut manfaat ide, pembaca, peluang Artikel Utama, dan (pada masa itu) nilai ganda di K-Rewards; ini **bukan** teks FAQ resmi.

### 3.3 Nilai atau rating artikel

FAQ resmi memakai istilah "nilai", "vote", dan "likes (rating)" (di halaman K-Rewards 2026), tetapi **tidak merinci label katanya**. Artikel pengguna 5 Juni 2021 menyebut pilihan: Aktual, Bermanfaat, Inspiratif, Menarik, Menghibur, dan Unik, serta bahwa "Tidak Menarik" sudah dihapus. **Status label itu pada Desember 2026 tidak berhasil dikonfirmasi ulang dari halaman resmi.** Di dokumen ini, fitur yang dipastikan adalah adanya sistem nilai/vote, bukan bunyi keenam kata tersebut.

### 3.4 Verifikasi akun

- **Centang biru (Verified User):** untuk pakar, figur publik, institusi tepercaya, atau penulis yang konsisten, berkualitas, dan fokus pada kategori tertentu. Bisa dicabut jika ada pelanggaran. Pengumuman resmi 27 Desember 2022 (diperbarui 5 Juli 2024): kualifikasi dasar antara lain minimal 100 konten, 3 konten dalam 6 bulan terakhir, tanpa pelanggaran selama 1 tahun, rasio Artikel Utama 20%, data profil lengkap (foto dan nama asli, minimal 2 akun media sosial). Terhitung Juli 2024 verifikasi dilakukan otomatis. Pengguna juga bisa merekomendasikan akun lewat formulir (FAQ menyebut ambang 40% Pilihan dan 20% Artikel Utama, plus konsistensi tema minimal 60%).
- **Centang hijau (validasi identitas):** secara resmi **ditiadakan per 1 Desember** (pengumuman 2022). Sebelumnya pernah memakai unggah scan identitas, lalu cukup nomor identitas; kebijakan itu sudah lewat.

### 3.5 K-Rewards (apresiasi uang)

Halaman resmi [https://www.kompasiana.com/k-rewards](https://www.kompasiana.com/k-rewards) dan pengumuman mekanisme 2026 (22 Januari 2026):

- Bentuk: saldo elektronik Go-Pay.
- Syarat ikut: minimal 50 konten dan 25.000 views sepanjang waktu, data lengkap, nomor di profil, serta **wajib mendapat 1 headline tiap bulan**.
- Skor 2026: 70% keterlibatan (komentar dikali 2 + likes/rating) dan 30% pageviews (dibagi 1.000), lalu dikonversi ke rupiah yang **fluktuatif** (tergantung jumlah penerima dan performa iklan).
- Pengumuman peringkat menampilkan 25 orang; selain itu dicek di menu profil.
- Ada ancaman diskualifikasi jika ada kecurangan komentar/likes dari akun duplikat.
- Angka rupiah pasti per bulan **tidak** diumumkan di halaman resmi.

### 3.6 Premium, iklan, event, komunitas

- **Premium** ([https://www.kompasiana.com/premium](https://www.kompasiana.com/premium)): manfaat yang tercantum di halaman resmi adalah akses lebih cepat, bebas paginasi halaman, dan draf tidak terbatas. Pembayaran di FAQ: transfer bank, GoPay, kartu kredit. Artikel pengguna (2022 dan 2025) menambah klaim bebas iklan, analitik lebih rinci, dan peluang eksposur; **itu belum dikonfirmasi di halaman resmi Premium** yang berhasil diunduh (halaman itu juga terpotong, mungkin ada manfaat lain yang tidak tampil).
- **Paginasi artikel** adalah kebiasaan Kompasiana (artikel panjang dipecah halaman). Ini justru kelemahan UX; DikabarinAja menampilkan artikel utuh.
- **Iklan dan kerja sama:** sales@kompasiana.com dan kerjasama@kompasiana.com; mediakit di [https://iklan.kompasiana.com/](https://iklan.kompasiana.com/). Mediakit menyebut "25 Komunitas Regional"; **angka itu mungkin kedaluwarsa** dan tidak diverifikasi ulang.
- **Event, kompetisi, Nangkring:** FAQ menyatakan ada kegiatan luring dan banyak kompetisi blog tiap bulan, di halaman Event. Nangkring adalah temu komunitas (sering bersponsor), masih dipakai sebagai label kegiatan di daftar event 2026 (hasil pencarian). Unduhan langsung situs event gagal, jadi rincian agenda tidak dicatat di sini.
- **Pesan pribadi:** FAQ menjelaskan fitur Percakapan (undang teman lewat nickname, notifikasi lonceng). Artikel pengguna 4 September 2026 menyebut pembaruan "Kirim Pesan" di Kompasiana Sekarang Beta.
- **Kategori (resmi, 9 Februari 2026):** ada peremajaan, antara lain penggabungan Inovasi ke Lyfe/Techlife, Humaniora dihilangkan (Sosial dan Budaya pindah ke VoxPop/Sociocultural), penyederhanaan Fiksiana dan Lyfe/Entertainment, plus kategori baru Sustainability, Kampusiana, dan Hands On. Travel Story dan Halo Lokal tetap. **Pohon kategori lengkap tidak disusun di sini** karena pengumuman itu hanya merinci yang berubah.
- **Aplikasi mobile resmi:** tidak berhasil dipastikan. Ada permintaan pengguna (2017) agar ada aplikasi Android dan iOS. Pencarian 2026 tidak menghasilkan listing toko resmi yang dapat dikonfirmasi. Jangan dianggap ada atau tidak ada.

### 3.7 Yang tidak disalin begitu saja

Kompasiana punya keunggulan ekosistem yang tidak bisa ditiru hanya dengan kode: merek Kompas, kemungkinan tayang di Kompas.com, tim moderator penuh waktu, dan mesin iklan yang membiayai K-Rewards. Menyalin syarat "wajib 1 headline per bulan" atau memotong artikel demi Premium akan merusak kepercayaan penulis, bukan mendekatkan mutu.

## 4. Tabel kesenjangan

Keterangan status: **ada** (sudah setara untuk kebutuhan beta), **sebagian**, **belum**. Effort: S (hari sampai beberapa hari, banyak konfigurasi), M (satu fase kerja dengan tes), L (lintas sistem, pembayaran, atau produk baru). Prioritas merujuk usulan, bukan keputusan.

| Fitur Kompasiana | Status di DikabarinAja | Cara mencapai | Effort | Prioritas |
| :--- | :--- | :--- | :--- | :--- |
| Daftar akun (email, Google, nomor HP) | Sebagian | Email sudah jalan. Google Sign-In adalah bawaan Forem (konfigurasi OAuth). Nomor HP tidak wajib; tetap demikian kecuali ada alasan kuat. Konfirmasi email menunggu SMTP. | S | Sedang, setelah SMTP |
| Artikel langsung tayang, moderasi belakangan | Sebagian | Perilaku sekarang mirip Kompasiana. F7 menambah antrean pra-terbit untuk akun baru atau konten terflag (pilihan mutu, bukan salinan). | M | Tinggi (F7) |
| Label Pilihan / highlight | Sebagian | Pakai `featured` yang sudah ada di beranda dan profil. Lengkapi badge di kartu, kuota, dan kriteria tertulis untuk kurator. Pilihan otomatis bagi penulis terverifikasi hanya setelah ada lencana (F11). | S–M | Tinggi (F8) |
| Artikel Utama / Headline (slot khusus, dipilih moderator) | Sebagian | Hero F2 baru menampilkan sorotan, belum ada status formal terpisah dari `featured`, belum ada 9 slot atau alur "angkat dari Pilihan". Perlu atribut atau peran pinned/headline plus UI moderator. | M | Tinggi (F8) |
| Featured Article (lawas diangkat lagi) | Belum | Tag terkurasi atau flag "diangkat" plus blok beranda; hindari menimpa Pilihan terbaru. | S | Sedang (F8) |
| Nilai/vote artikel bermakna | Belum | Konfigurasi `config/reactions.yml` dan i18n, lalu tampilkan di kartu dan halaman baca. Jangan mengunci ke enam kata lama Kompasiana sebelum dipastikan; pilih kosa kata sendiri. | M | Tinggi (F9) |
| Widget Nilai Tertinggi (jendela 12 jam) | Belum | Query reaksi berjendela waktu, widget beranda mengikuti pola Terpopuler F2. | S–M | Sedang (F9) |
| Terpopuler | Sebagian | Tab dan sidebar F2 sudah ada; jendela waktu dan rumus vote plus pembaca bisa diselaraskan nanti. | S | Rendah |
| Tren Pekan Ini (data Google) | Belum | Butuh Search Console dan traffic organik. Ditunda. | L | Rendah |
| Topik Pilihan | Belum | `Settings::Campaign`, featured tags, halaman/tag, widget beranda. | S | Tinggi (F10) |
| Pohon kategori yang sangat lebar | Sebagian | Sembilan kanal sudah cukup untuk portal opini. Kategori Kompasiana jauh lebih luas (termasuk fiksi, kampus, ulasan produk). Tambah kanal hanya jika ada kebutuhan nyata. | S | Rendah |
| Centang biru / penulis terverifikasi | Belum | Badge Forem + kriteria admin + tampilan di profil dan kartu. Jangan unggah KTP atau scan identitas. | M | Sedang–tinggi (F11) |
| Centang hijau / validasi KTP | Tidak ditiru | Kompasiana sendiri sudah meniadakan centang hijau. | - | Tidak |
| K-Rewards (uang ke Go-Pay) | Belum | Kode baru, metrik, payment gateway, anti-fraud, halaman transparan. Wajib keputusan user dulu. | L | Ditunda |
| Akun Premium berbayar | Belum, sebagian manfaat sudah default | Draf Forem tidak terbatas; artikel tidak dipaginasi. Meniru Premium tidak mendesak. | L | Tidak dianjurkan dulu |
| Event, kompetisi, Nangkring | Belum | Model `Event` Forem (meetup/challenge), Pages, Listings. Intinya kerja operasional. | S–M | Sedang (F10, ops dulu) |
| Komunitas regional | Belum | Organizations Forem, jika suatu saat dibutuhkan. | S | Rendah |
| Pesan pribadi / Percakapan | Belum | Tidak ada chat bawaan di Forem saat ini. Membangun DM dari nol berisiko (moderasi, spam). Lebih aman memakai email atau grup eksternal. | L | Rendah, tidak dianjurkan dulu |
| Follow dan lini masa | Ada | Bawaan Forem. | - | - |
| Komentar, laporkan, kunci diskusi | Sebagian | Sudah ada plus moderator kanal (F5b). Hak kelola komentar oleh pemilik artikel masih lebih sempit daripada bunyi FAQ Kompasiana (hapus komentar di tulisannya). | S | Sedang |
| Laporan pelanggaran dan pedoman | Ada | `/report-abuse`, footer, pedoman di komentar. Isi halaman tata kelola masih DRAFT. | S | Sedang (isi teks) |
| Notifikasi lonceng | Ada | Notifikasi dalam aplikasi Forem. | - | - |
| Notifikasi email | Belum (infrastruktur) | SMTP Brevo, sisa F6. | S | Tinggi (sisa F6) |
| Bagikan tulisan | Ada | WhatsApp dan salin tautan (F3). | - | - |
| Analitik penulis | Sebagian | Dasbor Forem (views, reaksi, komentar). Perhalus bahasa dan metrik jika penulis membutuhkannya. | M | Sedang |
| Iklan | Belum dikonfigurasi | Billboard Forem, setelah ada pengunjung. | S | Sedang, belakangan |
| Aplikasi mobile resmi | Tidak dipastikan di Kompasiana | Staging sudah responsif. Aplikasi toko tidak masuk fase dekat. | L | Tidak sekarang |
| Tanggapi dengan Artikel | Belum | Tautan artikel induk atau format debat; cocok sebagai pembeda (F12). | M | Sedang (pembeda) |
| Batas laju terbit (anti-spam) | Belum disetel khusus | Batas laju dan filter spam Forem; bisa ikut F7. | S | Sedang (F7) |
| Wajib sumber untuk media sisipan | Sebagian | Caption cover sudah ada. Kewajiban sumber di gambar dalam badan artikel belum dipaksa. | S–M | Sedang (F12) |
| Tayang silang ke portal berita besar | Tidak relevan disalin | Itu keunggulan ekosistem KG Media. Kemitraan, jika ada, urusan bisnis belakangan. | - | - |
| Pusat bantuan / FAQ lengkap | Sebagian | Halaman Pages belum menjadi pusat bantuan. | S | Sedang |
| Profil dan editor tulis | Ada | F4. Sisa: lencana, pin, auto-save server, sisa string Inggris. | S | Rendah (sisa) |

## 5. Ide pembeda (realistis)

Dipilih yang masuk akal untuk portal opini Indonesia, bisa bertumpu pada Forem, dan tidak menuntut skala Kompasiana.

1. **Label Opini vs Fakta, plus sumber wajib.** Penulis menyatakan jenis tulisan. Klaim faktual (angka, kutipan peristiwa, data) wajib punya sumber atau catatan "belum terverifikasi". Alasan: di Indonesia, blog opini sering tercampur dengan berita yang tidak jelas sumbernya; ini membangun kepercayaan lebih cepat daripada mengejar jumlah tayang. Fondasi: field metadata atau tag wajib di editor F4, validasi mirip kewajiban kanal, microcopy di form.
2. **Kurasi transparan dan mentor penulis baru.** Lanjutkan F7: antrean, Perlu Revisi, dan catatan yang spesifik (bukan penolakan diam-diam). Kriteria Pilihan dan Headline dipublikasikan. Alasan: keluhan berulang di ekosistem Kompasiana adalah aturan kurasi yang terasa tidak jelas. Fondasi: F5 catatan kurator (sekarang privat), F7, halaman pedoman.
3. **Tanggapan dan debat terstruktur.** Pembaca bisa "tanggapi dengan artikel", dan beranda atau halaman baca menampilkan pasangan pro-kontra atau ramai diskusi. Alasan: opini hidup dari sanggahan yang sopan, bukan hanya kolom komentar. Fondasi: seri Forem, tautan kanonis, atau field `in_reply_to` ringan; bukan merakit jejaring sosial baru.
4. **Kolaborasi penulis.** Dua atau tiga penulis merilis opini bersama, atau lembaga memakai halaman Organization. Alasan: investigasi warga dan tulisan lintas bidang lebih kuat jika dikerjakan berdua. Fondasi: `CoAuthorInvitation` dan Organizations, tinggal diangkat di UI editor dan kartu.
5. **Lencana kontributor yang jujur, tanpa KTP.** Lencana "penulis terpercaya", "rajin merespons komentar", atau "sumber lengkap" berdasarkan rekam jejak, bukan unggah identitas. Alasan: centang tetap berguna sebagai sinyal, tetapi unggah identitas bermasalah secara privasi (Kompasiana pun sudah mundur dari scan KTP). Fondasi: Badges Forem dan peran `trusted`.
6. **Jika suatu saat ada apresiasi uang, rumusnya dipublikasikan.** Jangan meniru angka fluktuatif yang hanya dipahami pengelola, atau syarat wajib headline yang mendorong tulisan asal tembus kurasi. Alasan: kepercayaan penulis adalah aset. Fondasi: dasbor analitik Forem, job hitung skor, payment gateway (keputusan terpisah).
7. **Artikel utuh plus opsi audio.** Pertahankan artikel tanpa pecahan halaman (sudah unggul), dan nanti tambah bacaan audio (rekaman penulis atau suara yang jelas ditandai buatan mesin). Alasan: banyak bacaan opini terjadi di ponsel. Fondasi: podcast Forem atau pemutar di halaman baca F3; jangan dipaksa di fase dekat.
8. **Kanal yang diasuh, bukan hanya tag.** Moderator kanal (sudah ada di F5b) merawat edisi mingguan, merangkum, dan menyapa penulis. Alasan: komunitas kecil yang aktif lebih tahan daripada portal besar yang dingin. Fondasi: F5b, Campaign, Event, email digest (setelah SMTP).

Ide yang **tidak** dianjurkan sekarang: aplikasi native, pesan pribadi dalam situs, Premium yang menjual hal yang sudah gratis (artikel utuh, draf tak terbatas), dan unggah identitas pribadi.

## 6. Usulan roadmap (belum disetujui)

Selesaikan dulu **sisa F6** (SMTP Brevo, alamat pengirim terverifikasi, lalu wajibkan konfirmasi email) dan **F7** (antrean pra-terbit + Perlu Revisi + graduasi kepercayaan). Baru kemudian fase di bawah ini, berurutan. Setiap fase tetap di `staging`, dengan tes, dan redeploy hanya setelah persetujuan.

### F8: Kurasi terlihat (setara Pilihan, Headline, artikel diangkat)

- **Isi.** Bedakan tiga sinyal di beranda dan kartu: Pilihan (`featured`), Headline/Artikel Utama (slot terbatas di hero, dipilih kurator dari yang sudah Pilihan), dan Artikel Diangkat (tulisan lawas yang relevan). Tampilkan badge. Tulis kriteria singkat untuk kurator. Jangan otomatisasi Pilihan sampai F11 ada.
- **Acceptance.** Moderator dapat menandai dan mencabut ketiga status itu; beranda menampilkan Headline di hero, Pilihan di feed, dan blok Diangkat jika ada isinya; kartu dan halaman baca memperlihatkan badge; flag mati mengembalikan perilaku sekarang.
- **Berkas yang mungkin tersentuh.** Model/admin artikel (`featured` plus atribut baru atau pin khusus), `app/views/opini/` (beranda, kartu, halaman baca), panel moderasi F5, locale, spek request beranda/kartu.
- **Risiko merge.** Sedang: sentuhan pada artikel dan beranda, sebaiknya lewat flag dan kolom tambahan, bukan menulis ulang alur `featured` upstream.
- **Keputusan user.** Nama label (pakai "Pilihan" dan "Utama", atau istilah lain), dan berapa slot hero.

### F9: Reaksi bermakna dan widget nilai

- **Isi.** Ganti label reaksi publik ke kosa kata Indonesia yang dipilih (contoh kerja: Bermanfaat, Inspiratif, Tajam, Setuju; final merujuk keputusan user). Jangan merusak slug lama secara ceroboh (data reaksi sudah tersimpan). Widget "Nilai teratas" untuk jendela waktu singkat di beranda.
- **Acceptance.** Pembaca dapat memberi satu atau beberapa nilai yang dipahami; kartu menampilkan agregat; widget beranda terisi jika ada data; reading list tetap terpisah.
- **Berkas.** `config/reactions.yml`, locale, partial kartu dan halaman baca, query widget, tes reaksi dan beranda.
- **Risiko merge.** Rendah sampai sedang. Mengubah slug reaksi berisiko pada data; lebih aman mengubah `name`/i18n dan tampilan.
- **Keputusan user.** Daftar kata nilai (jangan menyalin buta label lama Kompasiana yang belum dikonfirmasi ulang).

### F10: Program editorial: Topik Pilihan dan kegiatan ringan

- **Isi.** Satu tema berjalan (Campaign + tag + widget + halaman). Kegiatan atau kompetisi ringan memakai `Event` atau Pages, diumumkan di beranda. Nangkring luring hanya jika pemilik portal ingin menggelarnya (itu kerja operasional, bukan syarat kode).
- **Acceptance.** Pengelola dapat merancang tema, penulis melihat ajakan di beranda dan saat menulis, daftar tulisan tema terkumpul di satu halaman.
- **Berkas.** Settings Campaign, view beranda/sidebar, mungkin editor (sorot tag tema), Pages/Event admin, locale.
- **Risiko merge.** Rendah.
- **Keputusan user.** Apakah ada kegiatan luring atau kompetisi berhadiah (jika berhadiah, ada urusan pajak dan pencairan).

### F11: Lencana penulis terpercaya

- **Isi.** Badge dan tampilannya di profil F4 serta kartu. Kriteria publik yang realistis untuk situs baru (jangan meniru ambang 100 artikel dan 20% Headline sejak hari pertama). Tanpa unggah identitas. Pencabutan jika ada pelanggaran.
- **Acceptance.** Admin dapat memberi dan mencabut lencana; lencana terlihat di profil dan halaman baca; kriteria ada di halaman bantuan.
- **Berkas.** Badge Forem, `app/views/opini/profile`, kartu dan header artikel, halaman Pages, mungkin peran `trusted`.
- **Risiko merge.** Rendah.
- **Keputusan user.** Kriteria, nama lencana, dan apakah verifikasi figur publik/lembaga diperlukan (kalau ya, alur manual dulu).

### F12: Pembeda kualitas: jenis tulisan, sumber, debat

- **Isi.** Field jenis tulisan (Opini / Fakta / Pengalaman / Fiksi, atau set yang lebih pendek), validasi sumber untuk klaim faktual atau media, dan "Tanggapi artikel ini" yang menautkan tulisan baru ke tulisan asal. Opsional: ko-penulis diangkat ke UI.
- **Acceptance.** Artikel baru tidak bisa terbit sebagai "fakta" tanpa sumber atau catatan; jenis tulisan tampil di kartu dan halaman baca; artikel tanggapan menampilkan tautan ke asal dan sebaliknya.
- **Berkas.** Editor F4 (`app/javascript/article-form/opini/*`), concern validasi artikel, kartu dan halaman baca, sedikit skema (kolom atau tag khusus), tes editor dan request.
- **Risiko merge.** Sedang: editor sudah sering disentuh sejak F4; wajib flag dan tes regresi.
- **Keputusan user.** Daftar jenis tulisan dan ketegasan validasi (wajib vs peringatan).

### Cadangan, bukan antrean dekat

- Memperhalus dasbor analitik penulis (bahasa Indonesia, metrik yang jujur).
- Billboard iklan, setelah ada pengunjung.
- Audio artikel atau podcast, setelah ada penulis yang mau merekam.
- Monetisasi/apresiasi uang (setara K-Rewards) dan Premium berbayar: **hanya setelah keputusan user**, desain terpisah, effort L, risiko tinggi (pembayaran, pajak, kecurangan, dukungan).
- Pesan pribadi dalam situs dan aplikasi toko: tidak dianjurkan pada tahap ini.

## 7. Keputusan yang diminta dari pemilik portal

1. Apakah urutan F8 sampai F12 di atas disetujui, atau F7 tetap dikerjakan lebih dulu tanpa menyisipkan fase lain? (Usulan: F7 dulu.)
2. Nama label kurasi dan jumlah slot Headline.
3. Daftar kata untuk nilai/reaksi pembaca.
4. Apakah verifikasi penulis diinginkan, dengan kriteria apa, dan tanpa penyimpanan identitas resmi?
5. Apakah akan ada apresiasi uang, kapan, dan lewat payment gateway apa (misalnya Midtrans, Go-Pay, transfer manual dulu)? Jika ya, rumus harus publik.
6. Apakah Premium berbayar diinginkan, padahal draf dan artikel utuh sudah tersedia tanpa bayar? (Usulan: tidak dulu.)
7. Apakah akan ada event luring atau kompetisi berhadiah dalam waktu dekat?
8. Sisa F6: alamat email pengirim yang sudah diverifikasi di Brevo, agar SMTP dan konfirmasi akun bisa diselesaikan.

## 8. Sumber

- FAQ Kompasiana: [https://www.kompasiana.com/bantuan/faq](https://www.kompasiana.com/bantuan/faq)
- Tentang Kompasiana (termasuk statistik 2024): [https://www.kompasiana.com/tentang-kompasiana](https://www.kompasiana.com/tentang-kompasiana)
- K-Rewards: [https://www.kompasiana.com/k-rewards](https://www.kompasiana.com/k-rewards)
- Mekanisme K-Rewards 2026 (akun resmi, 22 Januari 2026): [https://www.kompasiana.com/kompasiana/69720285ed6415047e7a2072/mekanisme-baru-k-rewards-2026](https://www.kompasiana.com/kompasiana/69720285ed6415047e7a2072/mekanisme-baru-k-rewards-2026)
- Kriteria verifikasi biru (akun resmi, diperbarui 5 Juli 2024): [https://www.kompasiana.com/kompasiana/63aa5d517bda02428d4f8c95/kriteria-terbaru-verifikasi-biru-kompasiana](https://www.kompasiana.com/kompasiana/63aa5d517bda02428d4f8c95/kriteria-terbaru-verifikasi-biru-kompasiana)
- Pengumuman validasi tanpa scan identitas (11 Mei 2022) dan peniadaan centang hijau (pengumuman 2022): [https://www.kompasiana.com/kompasiana/627b28bc7901691bd95a0362/kini-validasi-akun-tidak-perlu-unggah-scan-identitas-pribadi](https://www.kompasiana.com/kompasiana/627b28bc7901691bd95a0362/kini-validasi-akun-tidak-perlu-unggah-scan-identitas-pribadi)
- Premium: [https://www.kompasiana.com/premium](https://www.kompasiana.com/premium)
- Penyesuaian kategori (akun resmi, 9 Februari 2026): [https://www.kompasiana.com/kompasiana/69899061ed641546e6007022/mulai-hari-ini-kategori-kompasiana-akan-disesuaikan](https://www.kompasiana.com/kompasiana/69899061ed641546e6007022/mulai-hari-ini-kategori-kompasiana-akan-disesuaikan)
- Mediakit iklan: [https://iklan.kompasiana.com/](https://iklan.kompasiana.com/)
- Event (gagal diunduh langsung; terdaftar sebagai sumber): [https://event.kompasiana.com/](https://event.kompasiana.com/)
- Pelengkap, artikel pengguna (bukan kebijakan resmi): nilai artikel (5 Juni 2021), manfaat Topik Pilihan (2021), manfaat Premium (2022 dan 2025), Nangkring, permintaan aplikasi (2017), pesan "Kompasiana Sekarang" (4 September 2026).
