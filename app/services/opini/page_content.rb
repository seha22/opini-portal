module Opini
  # Teks placeholder halaman tata kelola (bahasa Indonesia). Bukan teks hukum final.
  module PageContent
    module_function

    ARTICLE_KINDS_HEADING = "## Jenis tulisan".freeze

    def about(name)
      <<~MD
        # Tentang #{name}

        #{name} adalah portal opini dan jurnalisme warga multi-penulis. Siapa pun dapat menulis analisis,
        sudut pandang, dan kisah dari lingkungannya, lalu dibaca dan didiskusikan secara sehat.

        ## Visi
        Menjadi ruang publik digital yang beradab, berbasis fakta, dan terbuka bagi beragam suara warga.

        ## Kanal
        Tulisan dikelompokkan ke dalam sembilan kanal: Opini, Nasional & Publik, Ekonomi & Bisnis,
        Teknologi & Digital, Humaniora & Sosial, Budaya & Gaya Hidup, Kesehatan & Wellness,
        Kisah & Perjalanan, serta Hiburan & Komunitas.

        ## Kurasi
        Tim moderator dan kurator menandai tulisan pilihan serta menindak konten yang melanggar pedoman.

        ## Hubungi Kami
        Lihat halaman [Kontak Pengaduan](/contact).
      MD
    end

    def code_of_conduct(name)
      <<~MD
        # Pedoman Komunitas #{name}

        ## Etika Menulis
        - Tulis dengan sudut pandang sendiri; sebutkan sumber data, kutipan, dan gambar.
        - Bedakan fakta dari opini. Cantumkan tautan sumber bila memungkinkan.
        - Gunakan bahasa yang santun dan hormati narasumber.

        ## Larangan
        - **SARA dan ujaran kebencian**: menyerang suku, agama, ras, antargolongan, gender, atau disabilitas.
        - **Plagiarisme**: menyalin karya orang lain tanpa izin dan atribusi.
        - **Hoaks dan disinformasi**: menyebarkan informasi yang sengaja dibuat menyesatkan.
        - Doxing, ancaman, pelecehan, konten dewasa eksplisit, spam, dan promosi berlebihan.

        ## Aturan Komentar
        - Kritik gagasan, bukan pribadi.
        - Tetap pada topik dan jangan membanjiri diskusi dengan komentar berulang.
        - Dilarang menyamar sebagai orang lain atau memakai banyak akun untuk memanipulasi diskusi.

        ## Sanksi Bertahap (garis besar)
        1. Peringatan dan permintaan perbaikan.
        2. Penyembunyian tulisan atau komentar.
        3. Pembatasan sementara hak menulis/berkomentar.
        4. Penangguhan atau penghapusan akun untuk pelanggaran berat atau berulang.

        ## Cara Melapor
        Gunakan tombol laporkan pada tulisan atau komentar, atau hubungi kami lewat halaman [Kontak Pengaduan](/contact).
      MD
    end

    def terms(name)
      <<~MD
        # Ketentuan Penggunaan #{name}

        ## 1. Penerimaan Ketentuan
        Dengan mengakses atau memakai #{name}, Anda menyetujui ketentuan ini beserta Pedoman Komunitas.

        ## 2. Akun
        Anda bertanggung jawab atas keamanan akun dan seluruh aktivitas di dalamnya.

        ## 3. Konten Pengguna
        Penulis tetap memegang hak cipta tulisannya dan memberi #{name} lisensi non-eksklusif untuk menampilkan,
        menyebarkan, dan mempromosikan tulisan tersebut di dalam layanan.

        ## 4. Konten yang Dilarang
        Lihat [Pedoman Komunitas & Komentar](/code-of-conduct).

        ## 5. Penindakan
        Pengelola dapat menyembunyikan konten atau menangguhkan akun yang melanggar ketentuan.

        ## 6. Perubahan
        Ketentuan dapat diperbarui sewaktu-waktu; penggunaan berkelanjutan berarti menyetujui perubahan.
      MD
    end

    def privacy(name)
      <<~MD
        # Kebijakan Privasi #{name}

        ## Data yang Kami Kumpulkan
        Data akun (nama, surel, nama pengguna), konten yang Anda unggah, serta data teknis penggunaan layanan.

        ## Penggunaan Data
        Untuk menjalankan layanan, menjaga keamanan, memoderasi konten, dan meningkatkan pengalaman pengguna.

        ## Berbagi Data
        Kami tidak menjual data pribadi. Data dapat dibagikan kepada penyedia layanan teknis atau bila diwajibkan hukum.

        ## Hak Anda
        Anda dapat meminta akses, perbaikan, atau penghapusan data melalui [Kontak Pengaduan](/contact).

        ## Penyimpanan dan Keamanan
        Kami menerapkan langkah wajar untuk melindungi data, namun tidak ada sistem yang sepenuhnya bebas risiko.
      MD
    end

    # Fork Opini Portal (F8): ringkasan docs/kriteria-kurasi.md untuk publik.
    def kriteria_kurasi(name)
      <<~MD
        # Kriteria Kurasi #{name}

        Kurasi dilakukan manusia oleh tim redaksi. Tidak ada penandaan otomatis.

        ## Pilihan
        Tulisan layak direkomendasikan: aktual dan faktual, utuh (bukan draf kasar), sumber jelas,
        serta berbahasa santun.

        ## Artikel Utama
        Yang terbaik dari tulisan Pilihan: argumen kuat, orisinal, dan relevan bagi pembaca luas.
        Jumlahnya dibatasi; Artikel Utama tertua turun otomatis ketika slot penuh.

        ## Diangkat Kembali
        Tulisan lama (terbit minimal 30 hari lalu) yang kembali relevan dengan isu terkini.
        Tanggal terbit asli tidak diubah.

        ## Catatan
        Label dapat dicabut kapan saja. Keberatan dapat disampaikan lewat halaman [Kontak Pengaduan](/contact).

        #{article_kinds_section}
      MD
    end

    def article_kinds_section
      kinds = Opini::ArticleKinds::KINDS.map do |kind|
        label = I18n.t("opini.kinds.options.#{kind}", locale: :id)
        explanation = I18n.t("opini.kinds.help.#{kind}", locale: :id)
        "- **#{label}**. #{explanation}"
      end
      [ARTICLE_KINDS_HEADING, "", *kinds].join("\n")
    end

    PROGRAM_TOPIC_WRITE_INSTRUCTIONS = "- Buka **Tulis tentang topik ini** pada Topik Pilihan di beranda. " \
                                       "Tag topik sudah terisi di editor.".freeze

    # Fork Opini Portal (F10): bantuan Topik Pilihan & Kegiatan. Tanpa hadiah uang atau pendaftaran berbayar.
    def program_topik(name)
      <<~MD
        # Program Topik Pilihan & Kegiatan

        #{name} menyorot satu **Topik Pilihan** pada satu waktu agar penulis dan pembaca berkumpul di tema yang sama.

        ## Cara Ikut Topik Pilihan
        #{PROGRAM_TOPIC_WRITE_INSTRUCTIONS}
        - Tulis sesuai pedoman komunitas. Menambahkan tag topik bersifat sukarela.
        - Semua tulisan bertag topik terkumpul pada halaman tag topik, lewat tautan **Lihat semua tulisan**.
        - Topik tayang selama beberapa pekan, lalu diganti topik berikutnya.

        ## Kegiatan
        Widget **Kegiatan** di beranda menampilkan kegiatan yang akan datang, misalnya tantangan menulis,
        pertemuan daring, atau siaran langsung. Setiap kegiatan punya halaman sendiri berisi detailnya.

        ## Catatan
        Program ini tidak menyediakan hadiah uang maupun pendaftaran berbayar.
        Pertanyaan dapat disampaikan lewat halaman [Kontak Pengaduan](/contact).
      MD
    end

    # Fork Opini Portal (F11): kriteria publik lencana Penulis Terpercaya. Tanpa unggah identitas.
    def lencana_penulis_terpercaya(name)
      <<~MD
        # Lencana Penulis Terpercaya

        Lencana **Penulis Terpercaya** adalah tanda publik bahwa seorang penulis di #{name} konsisten menulis dengan
        baik dan menaati pedoman. **Kami tidak meminta KTP, pindaian identitas, atau nomor identitas apa pun.**

        ## Kriteria Minimum
        - Akun berusia minimal 60 hari.
        - Minimal 5 artikel terbit.
        - Minimal 2 di antaranya berlabel Pilihan atau Artikel Utama. Satu tulisan dihitung satu kali.
        - Tidak sedang dikenai sanksi (ditangguhkan, ditandai spam, atau komentar ditangguhkan).
        - Profil lengkap: nama, foto profil, ringkasan diri, dan minimal satu tautan (situs atau media sosial).

        Tim redaksi menilai kualitas tulisan, kesesuaian foto profil, dan kepatuhan terhadap pedoman,
        lalu memberikan lencana secara manual.

        ## Pencabutan
        Lencana dapat dicabut bila ada pelanggaran [Pedoman Komunitas](/code-of-conduct).

        ## Catatan
        Lencana adalah sinyal bagi pembaca. Lencana tidak mengubah hak menulis atau proses tinjauan tulisan Anda.
        Verifikasi figur publik atau lembaga belum tersedia. Pertanyaan dapat disampaikan lewat halaman
        [Kontak Pengaduan](/contact).
      MD
    end

    def contact(name)
      <<~MD
        # Kontak Pengaduan #{name}

        ## Laporan Konten
        Gunakan tombol laporkan pada tulisan atau komentar agar moderator dapat meninjau.

        ## Pengaduan, Hak Jawab, dan Koreksi
        Sampaikan pengaduan, permintaan hak jawab, atau koreksi lewat surel pengelola portal
        (alamat resmi akan diisi pemilik portal).

        ## Informasi yang Diperlukan
        Tautan konten, penjelasan masalah, dan kontak Anda agar dapat kami tindak lanjuti.

        ## Waktu Tanggapan
        Kami berupaya menanggapi dalam waktu wajar; target waktu akan ditetapkan pemilik portal.
      MD
    end
  end
end
