# Rencana Desain F7 — Antrean Tinjauan Pra-Terbit & Perlu Revisi (Opini Portal / DikabarinAja)

Dibuat 7 Des 2026 dari penelusuran kode `staging` (a58ec1912). **Tahap desain saja: belum ada kode, migrasi, atau flag yang dibuat.**
Acuan: spesifikasi bag. 3.1–3.2 dan 3.5, `docs/rencana.md` (F7), `docs/analisis-kompasiana.md` (kurasi transparan + mentor penulis baru), `docs/panduan-moderasi.md` (F5/F5b), `AGENTS.md`.
Karena F7 menyentuh alur publish inti, dokumen ini **wajib disetujui user dulu** (bagian 9 berisi 6 pertanyaan keputusan) dan implementasinya wajib disertai tes regresi alur publish (bagian 8).

---

## 0. Ringkasan dalam bahasa awam

- Penulis baru yang menekan **Terbitkan** tidak langsung tayang. Tulisannya disimpan sebagai draf dan masuk **antrean tinjauan**. Penulis melihat status "Menunggu tinjauan" di dasbor dan di editor.
- **Peninjau** (admin, super moderator, dan moderator kanal untuk artikel di kanalnya) membuka antrean, membaca, lalu memilih: **Terbitkan**, **Perlu revisi** (dengan catatan spesifik dan daftar alasan siap pakai), atau **Tolak** (dengan alasan wajib).
- Bila **Perlu revisi**, penulis mendapat notifikasi di aplikasi plus email, memperbaiki tulisan, lalu menekan **Ajukan ulang**.
- Setelah beberapa artikel lolos tanpa masalah (usulan: 3), penulis **lulus** dan seterusnya terbit langsung. Admin bisa mencabut atau memberi status lulus kapan saja.
- Semua ini dikendalikan flag `opini_review`. Flag mati = perilaku Forem asli 100%. Tidak ada perubahan makna kolom `published`: artikel yang belum disetujui memang belum `published`, jadi feed, pencarian, notifikasi pengikut, webhook, dan cache tidak perlu diubah.

---

## 1. Temuan penelusuran (yang menentukan desain)

| Hal | Temuan di kode | Implikasi untuk F7 |
| :-- | :-- | :-- |
| Jalur publish web | `ArticlesController#create/#update` → `Articles::Creator` / `Articles::Updater` (`published` dikirim dari editor Preact `articleForm.jsx#onPublish` / `onSaveDraft`). Setelah sukses, editor berpindah ke `current_state_path` (artikel bila `published`, `?preview=<password>` bila draf). | Bila server menyimpan sebagai draf, editor otomatis mengarah ke halaman pratinjau. Tidak perlu ubah alur JS dasar. |
| Jalur publish API | `Api::ArticlesController` (concern, dipakai v0/v1) memanggil **Creator/Updater yang sama**. | Gerbang di level Creator/Updater/model otomatis berlaku untuk API. |
| Jalur lain yang bisa membuat `published=true` | Front matter (`evaluate_front_matter` di `Article` mengisi `published` dari `body_markdown`), `Feeds::Import` (`Article.create!`), `ScheduledAutomations::Executor` (`Article.new`), `Articles::Unpublish` (via Updater, arah sebaliknya), `Admin::WelcomeController`. | Gerbang di Creator/Updater **bocor** lewat front matter dan Article langsung. Satu-satunya titik yang melihat semua: **callback `before_validation` di model `Article`**, setelah `evaluate_markdown` dan `set_published_date`. |
| Semantik `published` | Scope `published` = `published = true AND published_at <= now`. Jadwal terbit = `published=true` dengan `published_at` di masa depan. `Articles::PublishWorker` (cron tiap menit) mengirim notifikasi untuk artikel `published` dengan `published_at` dalam 30 menit terakhir yang belum punya `context_notifications_published`. | Artikel yang di-approve lewat Updater (`published: true`, `published_at: now`) otomatis ditangkap PublishWorker: pengikut, mention, dan Slack ikut jalan tanpa kode baru. |
| Efek samping publish | `Article` callback: `create_conditional_autovomits` (HandleSpamWorker saat `published` berubah), `bust_cache`, `async_score_calc`, embedding, `generate_social_image`. `Updater`: hapus notifikasi bila jadi unpublished, `refresh_auto_audience_segments`, `complete_onboarding_first_post` bila `became_published?`. | Karena approve memakai `Updater` yang sama, semua efek samping tetap identik dengan terbit normal. Spam handler baru jalan saat approve (artikel draf tidak diperiksa spam sebelumnya: dicatat sebagai risiko kecil, lihat bag. 7). |
| Rate limit | `Creator#rate_limit!` memakai `published_article_antispam_creation` untuk akun "baru" (`user_considered_new_days`, default 3 hari), `published_article_creation` untuk lainnya; `Updater` memakai `article_update`. Dihitung dari artikel yang dibuat, bukan dari `published`. | Tidak berubah. Rate limit tetap melindungi dari banjir pengajuan. |
| Peran | `trusted` memberi **akses Mod Center dan hak moderasi konten orang lain** (`ModerationsController#index` hanya untuk `trusted?`; `ArticlePolicy#moderate?`). `limited` hanya menandai (dipakai mis. notifikasi moderasi); `Settings::Authentication.new_user_status=limited` menambah peran itu saat daftar. `warned/comment_suspended/suspended/spam` sudah diblok di `require_user_in_good_standing!`. | **Jangan** memakai `trusted` Forem sebagai "lulus": penulis lulus akan ikut bisa memoderasi orang lain. Pakai peran sendiri (bag. 3). |
| Mod Center | `Moderations::ArticleFetcherService` hanya memuat `Article.published` dalam periode feed. `/mod/:tag` sudah dipakai route tag. | Antrean tinjauan harus layar terpisah. Antrean tidak boleh ditumpangkan ke `/mod`. |
| Laporan | `FeedbackMessage` (halaman `/report-abuse`, tipe `abuse-reports`) dan reaksi `vomit` oleh moderator. Tidak ada status "ditahan" untuk artikel terbit. | "Terflag setelah terbit" bisa **dibaca** dari dua sumber ini tanpa data baru (bag. 2.3). |
| Editor | `articleForm.jsx` memakai `submitArticle`; F4 sudah menambahkan panel Opini (`app/javascript/article-form/opini/*`), data lewat `data-opini-editor`. | Banner status, label tombol ("Ajukan untuk Ditinjau"), dan catatan revisi dikirim lewat payload Opini yang sama. |
| Dasbor | `dashboards/_dashboard_article.html.erb` menampilkan tombol "Draf" untuk `!published`. | Cukup satu penyisipan partial status. |
| Notifikasi in-app | `NotificationDecorator#to_partial_path` → `notifications/<notifiable_type>`; `_article.html.erb` bercabang per `action` ("Published", "CoAuthor", "Moderation", ...). Ada unique index `(user, notifiable, action)`. | Pakai `notifiable = Article`, `action = "OpiniReview"`; tambah satu cabang `elsif` di `_article.html.erb`. Notifikasi lama dihapus lalu dibuat ulang tiap putaran. |
| Email | SMTP Brevo aktif; ActiveJob memakai Sidekiq (F6), `deliver_later` terverifikasi. | Mailer baru `Opini::ReviewMailer` (`deliver_later`). |

---

## 2. Titik hook terkecil dan arsitektur

### 2.1 Pilihan yang dipertimbangkan

| Opsi | Cara | Kelebihan | Kekurangan | Putusan |
| :-- | :-- | :-- | :-- | :-- |
| A | Ubah `params[:published]` di `Articles::Creator` dan `Articles::Updater` | Dekat dengan kontrol | Bocor lewat front matter, Feeds, Automations; dua file inti diubah | Tidak |
| B | **Callback `before_validation` di `Article` (via concern `Opini::ArticleReview`)** | Satu titik menangkap semua jalur; `Creator`/`Updater` tak diubah; efek samping hilir tidak terpicu karena `published` memang tidak berubah | Callback mengubah atribut di model inti (satu baris include + satu baris callback di `article.rb`) | **Dipilih** |
| C | Policy (`ArticlePolicy#publish?`) menolak 422 | Tanpa mengubah data | Penulis kehilangan alur "diajukan"; menolak keras itu buruk untuk UX | Tidak |

### 2.2 Cara kerja gerbang (pseudocode)

```
before_validation :opini_review_gate   # setelah set_published_date
def opini_review_gate
  return unless Opini::Review.enabled?                  # flag opini_review + ENV OPINI_REVIEW_ENABLED
  return unless will_save_change_to_published? && published
  return if opini_review_bypass                         # attr_accessor, dipasang Approve service
  return if Opini::Review.exempt?(user, self)           # lihat 3
  # Penulis baru mencoba terbit:
  return errors.add(:base, :opini_review_rejected) if review&.ditolak?   # artikel ditolak tidak bisa diterbitkan
  Opini::Review::Submit.stage(self)    # published=false; simpan published_at pilihan penulis (jadwal) di review; kosongkan published_at otomatis
end
after_save: bila stage → Opini::Review::Submit.record!(self)   # buat/ubah baris review + event, kirim notifikasi (after_commit)
```

Catatan penting:
- Gerbang hanya aktif pada **transisi draf → terbit** (`published` berubah jadi true). Artikel yang sudah terbit lalu diedit tidak lewat gerbang (lihat 5.2).
- Artikel yang **pernah disetujui** (`review.disetujui?` atau `ever_published?`) dan di-unpublish lalu terbit lagi oleh penulis **tidak** ditinjau ulang.
- Respons ke editor tetap 200 dengan `current_state_path` = pratinjau draf. Halaman pratinjau menampilkan banner "Menunggu tinjauan".
- Request API: respons `show` memuat `published: false` (jujur) dan, via perluasan di bag. 6, kolom `review_status` pada `/api/articles/me`. Tidak ada kode HTTP khusus: API tidak rusak.

### 2.3 Data model

Dua tabel baru, **tanpa mengubah tabel `articles`** (tabel panas upstream; rollback mudah).

`article_reviews` (satu baris aktif per artikel):

| Kolom | Tipe | Catatan |
| :-- | :-- | :-- |
| `id` | bigint | |
| `article_id` | bigint, unik, FK `articles` (`on_delete: cascade`) | |
| `author_id` | bigint, FK `users` | disalin agar antrean tidak perlu join berat |
| `state` | string, not null | `menunggu_tinjauan`, `perlu_revisi`, `ditolak`, `disetujui` |
| `round` | integer, default 1 | putaran pengajuan (naik tiap ajuan ulang) |
| `channel` | string, nullable | slug kanal resmi pertama di artikel (untuk filter dan pembagian peninjau); nilai diperbarui tiap ajuan |
| `requested_published_at` | datetime, nullable | waktu terbit/jadwal yang dipilih penulis |
| `submitted_at` | datetime | dasar hitungan SLA |
| `reviewer_id` | bigint, nullable, FK users | peninjau terakhir yang bertindak |
| `reviewed_at` | datetime, nullable | |
| `content_digest` | string, nullable | hash judul+isi saat diajukan (deteksi "diedit sejak diajukan") |
| `created_at`, `updated_at` | | |
| Indeks | `(state, submitted_at)` parsial `WHERE state='menunggu_tinjauan'`; `(author_id)`; `(channel, state)` | |

`article_review_events` (riwayat, append-only; sumber **riwayat catatan revisi**):

| Kolom | Tipe | Catatan |
| :-- | :-- | :-- |
| `id`, `article_review_id` (FK, cascade), `article_id` | | |
| `actor_id` | bigint, nullable | penulis atau peninjau |
| `kind` | string | `diajukan`, `diajukan_ulang`, `ditarik`, `perlu_revisi`, `ditolak`, `disetujui`, `dikembalikan_ke_draf` (artikel terbit ditarik karena laporan), `trust_dicabut` |
| `round` | integer | |
| `reason_codes` | string[] | kode checklist (bag. 4.3), mis. `sumber_kurang`, `judul_menyesatkan` |
| `note` | text, maks 2000 | catatan untuk penulis (wajib untuk `perlu_revisi` dan `ditolak`) |
| `internal_note` | text, nullable | catatan antarperninjau, **tidak** ditampilkan ke penulis |
| `created_at` | datetime | |

Peta ke status yang diminta:

| Status tampil | Sumber |
| :-- | :-- |
| Draf | `published=false` dan tidak ada baris review (termasuk setelah penulis menarik ajuan) |
| Menunggu tinjauan | `article_reviews.state = menunggu_tinjauan` |
| Perlu revisi | `state = perlu_revisi` (artikel tetap draf, bisa diedit, tombol **Ajukan ulang**) |
| Ditolak | `state = ditolak` (artikel tetap draf, tidak bisa diterbitkan; penulis dapat menyalin ke artikel baru) |
| Terbit | `published=true` (review `disetujui` bila lewat antrean; tidak ada baris bila pengecualian) |

Catatan: "ditarik" (penulis membatalkan ajuan) mengembalikan artikel ke draf biasa: baris review dihapus dan event `ditarik` dicatat (event bertahan lewat `article_id`, bukan hanya FK review; karena itu `article_review_events.article_review_id` boleh null saat review dihapus).

Peran tambahan: **`opini_trusted_writer`** (peran rolify kustom pada `roles`, tanpa tabel baru). Lihat 3.2.

Migrasi: dua file `create_table` (aman, tabel baru), nol backfill otomatis. Tidak ada `ALTER` pada tabel besar.

---

## 3. Aturan antrean dan graduasi

### 3.1 Siapa masuk antrean (`Opini::Review.exempt?` = tidak masuk)

Gerbang menahan artikel **kecuali** salah satu benar (urut cek, murah ke mahal):

1. Flag `opini_review` mati, atau ENV `OPINI_REVIEW_ENABLED=false` (lihat 6.1).
2. Penulis admin / super moderator / `trusted` / tag moderator (`ArticlePolicy#elevated_user?` plus peran tag moderator): mereka peninjau, tidak ditinjau.
3. Penulis memegang peran `opini_trusted_writer` **dan** tidak sedang `limited`/`warned`.
4. Artikel ini pernah disetujui (republish).
5. Jenis konten bukan `full_post` (mis. `status`): bukan tulisan opini; dilewatkan (keputusan bawaan, murah dibalik).

Sisanya masuk antrean. Aturan tambahan yang **memaksa antrean** walau lulus (jaring pengaman): penulis `limited`, atau punya `ditolak` dalam 30 hari terakhir.

### 3.2 Graduasi trust (rekomendasi: peran sendiri, bukan `trusted` Forem)

- Alasan: `trusted` Forem membuka Mod Center dan hak moderasi konten orang lain. Penulis lulus tidak boleh otomatis jadi moderator.
- Peran baru `opini_trusted_writer` memberi satu hal saja: **tulisan tidak ditinjau pra-terbit**.
- Pemberian otomatis: saat artikel disetujui (`Opini::Review::Approve`), bila penulis kini punya **N artikel disetujui** (usulan N = 3), tidak ada `ditolak` dalam 90 hari, bukan `limited/warned` → beri peran dan kirim email/notifikasi "Selamat, tulisanmu kini terbit langsung".
- Pencabutan: peninjau (admin/super moderator) lewat tombol di panel peninjau; otomatis bila penulis kena `warned/limited/suspended` atau artikelnya dikembalikan karena pelanggaran berat. Setiap perubahan dicatat sebagai event `trust_dicabut` / audit log.
- "Umur akun" tidak jadi syarat sendiri (rate limit antispam 3 hari Forem sudah ada); dipakai sebagai **pengaman**: akun < 24 jam tidak boleh lulus otomatis walau hitungannya terpenuhi (cegah akun kloning). Dapat dimatikan.
- Penulis lama (sebelum flag nyala): tidak otomatis lulus. Disediakan task eksplisit `opini:review:grandfather[N]` yang memberi peran ke akun dengan ≥ N artikel terbit (dijalankan manual setelah user memutuskan, lihat Q4).

### 3.3 Konten yang terflag/dilaporkan **setelah** terbit (rekomendasi: tidak kembali otomatis)

- Artikel yang sudah tayang **tidak diturunkan otomatis** karena dilaporkan: penurunan otomatis oleh pelapor bisa disalahgunakan.
- Layar peninjau punya tab **Dilaporkan** (read-only dari data yang sudah ada): artikel terbit yang punya `FeedbackMessage` terbuka (URL laporan mengandung path artikel) atau reaksi `vomit` terbaru, diurutkan dari yang paling banyak.
- Aksi peninjau pada tab ini: **Biarkan** (tandai selesai, tanpa perubahan), **Kembalikan ke draf dengan catatan revisi** (memakai `Articles::Unpublish` lalu membuat review `perlu_revisi`, event `dikembalikan_ke_draf`), atau jalur sanksi/hapus bawaan Forem (admin).
- Pengembalian karena pelanggaran juga dapat mencabut peran lulus penulis (opsional di dialog).
- Spam yang terdeteksi `Spam::Handler` tetap ditangani Forem apa adanya (hapus/sanksi). Tidak dibuat jalur baru.

### 3.4 Siapa meninjau

| Peninjau | Cakupan |
| :-- | :-- |
| Admin, super moderator | Semua antrean, semua kanal, juga artikel tanpa tag kanal resmi |
| Tag moderator kanal resmi | Artikel yang memiliki tag kanal tersebut. Memakai aturan F5b yang sudah ada: `Opini::Moderation.channel_moderator?` (peran dibaca langsung dari DB, bukan cache, tag cukup salah satu kanal resmi di artikel) |
| `trusted` biasa tanpa peran kanal | Tidak (hindari perluasan hak tak sengaja) |
| Penulis sendiri | Tidak pernah (dilarang meninjau artikel sendiri, termasuk admin; admin/mod sendiri dikecualikan dari gerbang jadi tak butuh) |

Pada artikel multi-kanal, siapa pun dari moderator salah satu kanalnya boleh bertindak; tindakan pertama menang. Penguncian ringan: saat peninjau membuka detail, ditampilkan penanda "sedang dilihat oleh X" (hanya informasi, tidak mengunci). Persetujuan membawa token `content_digest`; bila artikel berubah sejak halaman dibuka, aksi ditolak dengan pesan "Artikel diedit, muat ulang" agar tak menyetujui versi yang tak dibaca.

---

## 4. UX

### 4.1 Penulis

- **Editor** (Preact, payload `data-opini-editor`): bila penulis kena gerbang, tombol utama berlabel **"Ajukan untuk Ditinjau"** (bukan "Terbitkan") dengan teks bantu singkat "Tulisan pertamamu ditinjau dulu, biasanya dalam 1–2 hari". Penulis lulus: label normal.
- **Banner status** di atas editor: Menunggu tinjauan (biru), **Perlu revisi** (kuning; menampilkan catatan terbaru dan alasan checklist), Ditolak (merah; alasan + tautan pedoman). Tombol: **Ajukan ulang** (sama dengan tombol utama, otomatis memakai teks itu pada status Perlu revisi), **Tarik ajuan** pada status menunggu.
- **Dasbor** (`/dashboard`): lencana status di baris artikel (Draf / Menunggu tinjauan / Perlu revisi / Ditolak / Terbit) lewat satu partial sisipan; filter "Perlu revisi" di bagian atas bila ada.
- **Halaman pratinjau draf** (`?preview=...`): banner "Menunggu tinjauan sejak ..." (hanya untuk pemilik).
- **Riwayat catatan**: tombol "Lihat riwayat" di banner, menampilkan semua putaran (siapa, kapan, alasan, catatan). Nama peninjau ditampilkan sebagai "Tim kurasi" (keputusan kecil di akhir bag. 9) agar penulis tidak mengejar individu; admin tetap melihat nama.
- Tulisan boleh diedit saat menunggu. Perubahan setelah diajukan ditandai ke peninjau ("diedit sejak diajukan").

### 4.2 Peninjau

- Layar baru **`/mod/tinjauan`** (route dideklarasikan **sebelum** `/mod/:tag`; menu "Antrean Tinjauan" ditambahkan ke tautan mod). Hanya untuk peninjau (bag. 3.4), `no_store` seperti halaman moderasi lain, tanpa `current_user` di view `opini/**` (aturan spec yang sudah ada: kirim `viewer:` sebagai local).
- Tab: **Menunggu** (default), **Perlu revisi** (menunggu penulis), **Dilaporkan** (3.3), **Riwayat** (tindakan terbaru).
- Filter: kanal (untuk admin; moderator kanal hanya melihat kanalnya), usia (lebih dari 24/48 jam disorot), jumlah putaran. Tiap baris: judul, penulis (jumlah artikel disetujui, lulus/tidak), kanal, usia, ringkasan 1 baris, tanda "catatan kurator" bila ada (F4/F5: `curator_note` tetap hanya terlihat peninjau).
- Detail: pratinjau penuh (render yang sama dengan pembaca), **checklist kurasi** dari spesifikasi 3.2, catatan kurator dari penulis, riwayat putaran sebelumnya.
- Aksi:
  - **Terbitkan** (opsi: juga tandai **Pilihan** `featured`, memakai fitur F5 yang ada).
  - **Perlu revisi**: pilih ≥1 alasan dari template + catatan bebas (wajib, ≥ 20 karakter).
  - **Tolak**: alasan template + catatan wajib; konfirmasi dua langkah.
  - Opsional: catatan internal; cabut/beri status lulus penulis.

### 4.3 Template alasan (kunci `reason_codes`, teks di locale)

Diturunkan dari checklist kurasi spesifikasi 3.2:

| Kode | Pesan ke penulis (ringkas) |
| :-- | :-- |
| `sumber_kurang` | Tambahkan sumber/rujukan untuk data atau fakta yang dikutip |
| `orisinalitas` | Tulisan terlalu mirip sumber lain; olah dengan sudut pandangmu |
| `judul_menyesatkan` | Judul tidak sesuai isi / terlalu sensasional; ubah agar jujur |
| `kanal_tidak_sesuai` | Pilih kanal yang sesuai isi |
| `keterbacaan` | Pecah paragraf, rapikan struktur |
| `cover_tidak_layak` | Cover buram/tidak relevan/bermasalah hak cipta |
| `promosi_terselubung` | Terindikasi iklan/promosi; hapus atau beri keterangan |
| `pelanggaran_pedoman` | Melanggar pedoman (spam, doxing, kebencian, melanggar hukum) |
| `terlalu_pendek` | Terlalu singkat untuk disebut opini; kembangkan argumenmu |
| `lainnya` | Lihat catatan |

`ditolak` dipakai untuk pelanggaran jelas (`pelanggaran_pedoman`, spam) dan duplikat berulang; selain itu pakai `perlu_revisi`. Setelah **3 putaran** revisi tanpa perbaikan, tombol Perlu revisi memberi peringatan agar peninjau mempertimbangkan Tolak atau diskusi dengan admin (tidak otomatis).

### 4.4 Notifikasi

| Peristiwa | Penerima | In-app | Email |
| :-- | :-- | :-- | :-- |
| Diajukan | Penulis | Ya (konfirmasi) | Tidak |
| Diajukan | Peninjau kanal + admin | Tidak per artikel | **Ringkasan harian** 08:00 WIB bila ada yang menunggu (bukan per artikel, hindari banjir) |
| Perlu revisi | Penulis | Ya (alasan + catatan) | Ya (isi catatan lengkap + tautan editor) |
| Ditolak | Penulis | Ya | Ya |
| Disetujui/terbit | Penulis | Ya | Ya (singkat). Pengikut memperoleh notifikasi "Published" bawaan lewat PublishWorker |
| Lulus (peran diberikan) | Penulis | Ya | Ya |
| Melewati SLA | Admin | Tidak | Masuk ringkasan harian |

Implementasi: `Notification` dengan `notifiable = Article`, `action = "OpiniReview"`, `json_data` berisi status dan ringkasan catatan. Karena unique index `(user, notifiable, action)`, notifikasi lama untuk artikel itu dihapus sebelum membuat yang baru. Email: `Opini::ReviewMailer` (turunan `ApplicationMailer`, pengirim `noreply@elzyna.com`, template bahasa Indonesia, `deliver_later`). Penulis yang menonaktifkan email notifikasi tetap menerima email status review (transaksional); itu ditulis di halaman pedoman.

---

## 5. Interaksi dengan fitur lain

### 5.1 Terbit terjadwal
- Penulis memilih jadwal, lalu menekan Terbitkan. Gerbang menyimpan pilihan di `requested_published_at` dan menahan sebagai draf menunggu tinjauan.
- Saat disetujui: bila `requested_published_at` masih di masa depan, artikel disimpan `published=true` dengan jadwal itu (tampil sebagai terjadwal, terbit otomatis oleh mekanisme Forem); bila sudah lewat, terbit sekarang (`published_at = now`).
- Artikel yang sudah terjadwal **sebelum** flag nyala tidak disentuh. Artikel terjadwal lalu penulis kehilangan status lulus: tetap terbit sesuai jadwal (dicatat sebagai batas yang diketahui).

### 5.2 Mengedit artikel yang sudah terbit (rekomendasi: tanpa tinjauan ulang)
- Default: edit setelah terbit tidak lewat antrean. Alasan: spam handler Forem (`create_conditional_autovomits`) tetap memeriksa perubahan isi; tinjauan ulang tiap edit membuat penulis enggan memperbaiki typo.
- Pengaman opsional (Q2): bila perubahan judul/isi **besar** (mis. >50% karakter berubah) pada penulis **belum lulus**, artikel dikembalikan ke antrean. Tidak dibangun di rilis pertama kecuali dipilih.

### 5.3 API
- `POST/PUT /api/articles` ikut gerbang (via model). Respons 201/200 dengan `published:false`. Ditambahkan `review_status` ke `GET /api/articles/me` (perluasan kecil di serializer; tanpa mengubah kolom lama).
- Kunci API milik admin/peninjau/lulus tidak terdampak.

### 5.4 Feed, cache, pencarian, webhook, pengikut
- Tidak berubah: artikel yang ditahan adalah draf (`published=false`), tidak masuk feed/pencarian/webhook/pengikut. Semua efek itu muncul saat approve lewat `Articles::Updater` (`became_published?`).
- `Opini::Review::Approve` memanggil `Articles::Updater.call(author, article, published: true, published_at: ...)` dengan `article.opini_review_bypass = true`, sehingga callback model dan sidekiq job upstream berjalan persis seperti publish biasa. Rate limit `article_update` penulis bisa menolak di kasus ekstrem: Approve menangkap `RateLimitChecker::LimitReached` dan mengulang lewat jalur `update` langsung (dicatat dalam tes).

### 5.5 Moderator Mod Center bawaan
- Tidak diubah. Mod Center tetap hanya untuk artikel terbit; antrean tinjauan layar baru.

---

## 6. Rekayasa

### 6.1 Feature flag dan ENV
- Flag `opini_review` (pola `FeatureFlag` + `Opini::Setup#setup_flag(:opini_review, "OPINI_REVIEW_ENABLED")` yang sudah dipakai F2–F5b): hanya dinyalakan otomatis bila flag belum pernah ada; ENV `OPINI_REVIEW_ENABLED=false` melewati; compose staging meneruskan ENV.
- **Usulan: flag dibuat MATI saat deploy pertama** (kebalikan flag F2–F5b) karena ini mengubah perilaku terbit; dinyalakan setelah uji manual di staging (satu perintah `rails opini:review:enable`) dan setelah keputusan Q4 (penulis lama). Default ENV compose `false`.
- Flag mati: gerbang tidak menahan apa pun; layar peninjau 404; banner tidak muncul; data lama tetap ada.

### 6.2 Migrasi
- Dua `create_table` baru (tanpa ALTER `articles`/`users`). `db/schema.rb` bertambah dua blok tabel. Tanpa backfill otomatis; backfill penulis lama via task eksplisit.
- Rollback: `drop_table` kedua tabel; flag mati sudah cukup sebagai pemutus darurat (tanpa deploy).

### 6.3 Berkas baru (namespace `opini`, tidak mengubah upstream)
`app/models/concerns/opini/article_review.rb` (gerbang + `has_one :opini_review`), `app/models/opini/{article_review,article_review_event}.rb`, `app/services/opini/review.rb` (+ `review/{submit,approve,request_revision,reject,withdraw,trust,reasons,queue}.rb`), `app/controllers/opini/reviews_controller.rb`, `app/policies/opini/review_policy.rb`, `app/views/opini/review/*`, `app/mailers/opini/review_mailer.rb` + views, `app/workers/opini/review_digest_worker.rb`, `app/javascript/article-form/opini/ReviewBanner.jsx` (+ tes Jest), `app/assets/stylesheets/opini/_review.scss`, `lib/tasks/opini_review.rake`, locale `views.opini.review.*` di 4 bahasa (en, fr, id, pt: `spec/i18n_spec.rb` wajib lulus), dokumen `docs/panduan-peninjauan.md`.

### 6.4 Berkas inti yang disentuh (semua berkomentar "Fork Opini Portal (F7)" dan dicatat di HANDOFF)

| Berkas | Perubahan | Risiko merge |
| :-- | :-- | :-- |
| `app/models/article.rb` | `include Opini::ArticleReview` + satu `before_validation :opini_review_gate` setelah `set_published_date` (sekitar baris 348) | Rendah-sedang (file sangat panas; konflik hanya bila upstream mengubah deretan callback persis di situ) |
| `config/routes.rb` | Blok route `/mod/tinjauan*` sebelum `/mod/:tag`, dan aksi (approve/revisi/tolak/tarik); alternatif `draw :opini_review` (satu baris) | Rendah |
| `app/views/dashboards/_dashboard_article.html.erb` | Satu `render "opini/review/status"` | Rendah |
| `app/views/notifications/_article.html.erb` | Satu cabang `elsif notification.action == "OpiniReview"` | Rendah |
| `app/views/articles/show.html.erb` | Banner pratinjau (satu `render` terbungkus flag); file ini sudah disentuh F3/F5 | Rendah |
| `app/services/opini/editor.rb` (milik fork) | Menambah kunci `review` di payload editor | Tidak ada |
| `app/services/opini/setup.rb` (milik fork) | Flag baru + ENV | Tidak ada |
| `app/views/moderations/*` / menu mod | Tautan "Antrean Tinjauan" (opsional) | Rendah |
| `docker-compose.coolify-staging.yml` | ENV `OPINI_REVIEW_ENABLED` | Tidak ada |

Tidak diubah: `Articles::Creator`, `Articles::Updater`, `Articles::PublishWorker`, `ArticlePolicy`, `ModerationsController`, semantik `published`, serializer API (kecuali penambahan `review_status` yang bersifat opsional dan ditunda ke F7b).

### 6.5 Risiko dan mitigasi

| Risiko | Mitigasi |
| :-- | :-- |
| Callback model mengubah `published` secara diam-diam | Hanya aktif saat flag nyala dan penulis belum lulus; respons editor jelas mengarah ke pratinjau + banner; tes regresi (bag. 8); komentar kode menyebut alasan |
| Front matter (`published: true` di body) | Callback di model setelah `evaluate_markdown`, jadi tertangkap (ada tes) |
| Spam di draf tidak diperiksa sebelum approve | Review manual adalah pemeriksaan; spam handler jalan saat approve; peninjau melihat skor/penanda spam yang ada |
| Antrean menumpuk, penulis frustrasi | SLA terlihat (usia, sorotan >48 jam), ringkasan harian, aturan lulus cepat (N=3), tombol tarik ajuan; tanpa auto-approve |
| `trusted` bocor ke penulis | Pakai peran kustom `opini_trusted_writer`, bukan `trusted` |
| Persetujuan versi yang berbeda dari yang dibaca | Token `content_digest` pada aksi |
| Merge upstream | Perubahan inti ≤ 6 berkas, masing-masing 1–5 baris; seluruh logika di `opini/` |
| Email gagal terkirim | `deliver_later` + Sidekiq retry; notifikasi in-app tetap ada; kegagalan tidak membatalkan keputusan review |
| Penulis `uji_f6` dan akun uji lain tertahan | Task `opini:review:grandfather` / akun admin; lihat Q4 |

---

## 7. Urutan kerja yang diusulkan (setelah disetujui)

| Sub-fase | Isi | Ukuran |
| :-- | :-- | :-- |
| **F7a** Fondasi | Migrasi + model, gerbang `before_validation`, `Submit/Approve/RequestRevision/Reject/Withdraw`, peran `opini_trusted_writer` + graduasi, flag/ENV/rake, tes model+service+regresi publish | **M** (±2 hari kerja) |
| **F7b** UX | Banner/label editor + Jest, dasbor, pratinjau, layar peninjau (`/mod/tinjauan`), template alasan, notifikasi in-app + email, locale 4 bahasa, panduan | **M–L** (±3 hari) |
| **F7c** Lanjutan | Tab Dilaporkan, ringkasan harian + SLA, `review_status` di API, pengaman edit-besar (bila dipilih), `grandfather` | **S–M** (±1,5 hari) |

Total estimasi: **L (±6–7 hari kerja agen)**, dapat dirilis bertahap (F7a bisa uji internal tanpa UI penuh karena admin bisa memakai rake/console). Deploy bertahap ke staging dengan flag mati lalu nyala.

---

## 8. Rencana tes

RSpec (pakai `--tag` sesuai konvensi repo; semua dijalankan lokal dengan PostgreSQL 17):

1. **Regresi alur publish (flag mati)**: `Articles::Creator`/`Updater` publish, draft, jadwal, unpublish; `ArticlesController` create/update; API v1 create/update/unpublish. Hasil harus identik dengan upstream.
2. **Gerbang (flag nyala)**: penulis baru `published:true` → draf + review `menunggu_tinjauan` + event; penulis lulus/admin/trusted/tag moderator → terbit langsung; `limited` dan `ditolak` ≤30 hari → antre walau lulus; republish artikel yang pernah disetujui → tidak antre; artikel `ditolak` tidak bisa diterbitkan (error 422, pesan Indonesia).
3. **Jalur bocor**: front matter `published: true` (v1), `Feeds::Import`, `ScheduledAutomations::Executor`, API `POST /api/articles` dengan kunci penulis baru.
4. **Jadwal**: pilihan jadwal tersimpan, approve sebelum/sesudah waktu jadwal.
5. **Approve**: efek samping upstream tetap muncul: `published_at` terisi, `PublishWorker` mengirim notifikasi pengikut (tes dengan `Notification` terkirim), mention, bust cache terjadwal, spam handler terjadwal, `nth_published_by_author`.
6. **Izin**: admin, super moderator, tag moderator kanal A tidak bisa meninjau artikel kanal B, penulis tidak bisa meninjau artikelnya, user biasa/`trusted` polos ditolak, `spam_or_suspended` ditolak; peran dicabut berlaku seketika (baca DB langsung).
7. **Graduasi**: N disetujui → peran diberikan; ada `ditolak` ≤90 hari → tidak; pencabutan; akun < 24 jam tertahan.
8. **Token `content_digest`**: edit setelah dibuka → aksi ditolak.
9. **Notifikasi/email**: notifikasi unik per putaran (hapus-lalu-buat), email terkirim via `deliver_later` (ActiveJob test adapter), isi catatan benar, tidak ada kebocoran `internal_note` dan `curator_note` ke penulis/publik/API.
10. **Request spec** layar peninjau: akses, filter kanal, `no_store`, tidak ada `current_user` di view `opini/**`.
11. **Jest**: banner editor tiga status, label tombol, tombol tarik/ajukan ulang.
12. `spec/i18n_spec.rb` (4 bahasa), rubocop, erblint, `bin/rails opini:setup` idempoten, migrasi up/down.
13. **Uji manual staging** (flag dinyalakan): akun baru (konfirmasi email aktif) mengajukan → peninjau kanal merevisi → penulis memperbaiki → terbit → email sampai di inbox milik user (hanya alamat milik user).

---

## 9. Pertanyaan keputusan untuk user (maks 6)

**Q1. Ambang lulus (N artikel disetujui).**
Rekomendasi: **N = 3**, tidak ada penolakan dalam 90 hari. Opsi: N = 1 (cepat, risiko spam lebih tinggi); N = 5 (ketat, penulis cepat jenuh); atau lulus manual saja (admin memberi peran).

**Q2. Artikel yang sudah terbit lalu diedit: perlu tinjauan ulang?**
Rekomendasi: **Tidak** (hanya spam handler Forem yang berjalan; tanpa pengaman tambahan di rilis pertama). Opsi: tinjau ulang bila perubahan besar (>50%) pada penulis belum lulus; atau tinjau ulang setiap edit untuk penulis belum lulus (ketat).

**Q3. Siapa boleh meninjau?**
Rekomendasi: **Admin + super moderator semua kanal, moderator kanal untuk kanalnya** (memakai peran yang sudah ada di F5b), penulis tak pernah meninjau tulisan sendiri. Opsi: hanya admin (paling sederhana untuk beta); atau tambahkan semua `trusted` (perlu hati-hati).

**Q4. Penulis yang sudah ada (mis. akun uji, penulis undangan beta) dianggap terpercaya?**
Rekomendasi: **Ya untuk penulis undangan beta yang sudah punya ≥ 1 artikel terbit** (task `opini:review:grandfather[1]` dijalankan manual saat flag dinyalakan); akun baru sesudahnya masuk antrean. Opsi: semua penulis lama lulus; atau tidak ada yang lulus (semua mulai dari nol).

**Q5. SLA / batas waktu tinjauan dan pengingat.**
Rekomendasi: **target 48 jam**, usia >48 jam disorot merah, ringkasan email harian 08:00 WIB ke admin dan moderator kanal; **tanpa auto-approve**. Opsi: target 24 jam; auto-approve setelah 7 hari (cepat tetapi mengurangi tujuan kurasi); atau tanpa pengingat email, hanya sorotan di layar.

**Q6. "Perlu revisi" versus "Tolak": dibedakan?**
Rekomendasi: **Dua-duanya ada.** Perlu revisi = bisa diperbaiki dan diajukan ulang (default, sifatnya mendidik); Tolak = pelanggaran jelas atau spam, artikel tidak bisa diajukan lagi dan menahan graduasi 90 hari. Opsi: hanya Perlu revisi (lebih lunak, penolakan lewat Perlu revisi + penulis menyerah); atau Tolak boleh diajukan ulang setelah 7 hari (banding).

Keputusan kecil yang saya putuskan sendiri (dapat dibalik): flag `opini_review` mati saat deploy pertama; nama peninjau ke penulis ditampilkan sebagai "Tim kurasi"; tab Dilaporkan hanya membaca data Forem tanpa penurunan otomatis; email status review bersifat transaksional; tipe `status` (bukan opini) dilewatkan dari antrean.

---

## 10. Batasan dan hal yang belum dicek

- Belum dicek di kode: bagaimana `Feeds::Import` memutuskan `published` di staging (fitur impor RSS umumnya tidak dipakai); gerbang model tetap menutupnya.
- Spike kecil di awal F7a (±30 menit): konfirmasi `NotificationDecorator`/`_article.html.erb` menerima `action = "OpiniReview"` tanpa konflik dengan `Notifications::RemoveAll` / `remove_all_by_action`.
- Spike kecil: pastikan `Articles::Updater` dengan `article.opini_review_bypass` melewati `check_limit!(:article_update)` pada penulis yang baru mengedit (jika terblokir, jalur Approve memakai `update` langsung dengan efek samping yang disalin, dan ditulis di HANDOFF).
- F7 tidak mencakup Pilihan/Headline berlapis (F8), apresiasi uang, atau lencana (F11).

## 11. Keputusan user (7 Des 2026, ±19.10 WIB) dan hasil spike

User menyetujui desain dengan **semua rekomendasi default**:

1. Ambang lulus **N = 3** artikel disetujui, tanpa penolakan dalam 90 hari (peran `opini_trusted_writer`).
2. Edit artikel yang sudah terbit **tidak** ditinjau ulang.
3. Peninjau: **admin + super moderator** (semua kanal) dan **moderator kanal** untuk kanalnya; penulis tidak meninjau tulisan sendiri.
4. **Grandfather** penulis lama dengan **≥ 1 artikel terbit** lewat task manual `opini:review:grandfather[1]` saat flag dinyalakan.
5. **SLA 48 jam**, sorotan merah setelahnya, **ringkasan email harian 08:00 WIB**, tanpa auto-approve.
6. **Perlu revisi** dan **Tolak** keduanya ada (Tolak final untuk artikel itu, menahan graduasi 90 hari).

Flag `opini_review` mati secara default. Implementasi bertahap F7a → F7b → F7c.

Hasil spike (bag. 10):

- **Notifikasi `action = "OpiniReview"`**: aman. `NotificationDecorator#to_partial_path` memilih `notifications/article` untuk notifiable Article (bukan reaksi, karena `reaction?`/milestone memeriksa `Milestone` di action). `Articles::Updater#remove_all_notifications` hanya menghapus action `Published`/`CoAuthor`; `Notifications::RemoveAll` (dipakai saat hapus artikel) menghapus semua notifikasi artikel, termasuk OpiniReview, yang memang diinginkan. Unique index `(user, notifiable, action)` → hapus notifikasi OpiniReview lama sebelum membuat yang baru.
- **Rate limit Updater saat approve**: `check_limit!(:article_update)` hanya gagal bila penulis melakukan > `Settings::RateLimit.article_update` (30) update dalam jendela 30 detik (penghitung di `Rails.cache`). Praktis tidak terjadi; `Approve` menangkap `RateLimitChecker::LimitReached` dan mengembalikan pesan "coba lagi sebentar" ke peninjau, tanpa jalur alternatif.
- **`Feeds::Import`/`ImportFromXml`**: membuat artikel lewat `Article.create!` dengan front matter `published: false` (`Feeds::AssembleArticleMarkdown`), jadi impor RSS menghasilkan draf; saat penulis menerbitkannya, gerbang model berlaku.

### Penyimpangan desain saat implementasi F7a (7 Des 2026)

Rincian dan alasan ada di `docs/HANDOFF.md` bagian "F7a".

1. Nama concern gerbang `Opini::ArticleReviewGate` (`app/models/concerns/opini/article_review_gate.rb`), bukan `Opini::ArticleReview`, karena nama itu dipakai model `Opini::ArticleReview`.
2. Berkas inti tambahan di luar tabel 6.4: `app/models/role.rb` (`opini_trusted_writer` masuk `Role::ROLES`, wajib karena Role memvalidasi nama) dan `spec/models/role_spec.rb`.
3. Pengajuan dicatat di `after_save` (transaksi yang sama dengan simpan artikel), bukan setelah commit. Notifikasi/email F7b tetap harus di after_commit.
4. Token `content_digest` dibandingkan dengan digest artikel saat ini (bukan saat diajukan). Menekan Terbitkan lagi saat menunggu tidak membuat event baru dan tidak menggeser `submitted_at`.
5. Review terbuka (`menunggu_tinjauan`/`perlu_revisi`/`ditolak`) mengalahkan pengecualian "pernah disetujui/pernah terbit" dan "penulis lulus", supaya artikel yang dikembalikan ke draf (3.3) ditinjau ulang. Staf tetap lolos.
6. Kanal resmi tetap wajib saat artikel diajukan (bila `opini_editor` nyala), lewat perubahan kecil di `Opini::ArticleEditorFields` (milik fork).
7. ENV compose `OPINI_REVIEW_ENABLED` default `true` (6.1 mengusulkan `false`) sesuai instruksi F7a: ENV hanya sakelar darurat, flag DB tetap mati sampai `opini:review:enable`.
8. Kunci locale `opini.review.*` di `config/locales/opini/review/*.yml` (6.3 menyebut `views.opini.review.*`; kunci view F7b tetap boleh di `views.opini.review`).
