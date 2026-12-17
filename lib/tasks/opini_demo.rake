# rubocop:disable Metrics/BlockLength, Layout/LineLength
namespace :opini do
  desc "Data contoh untuk tangkapan layar (F3). HANYA development; idempoten (kunci: judul)."
  task demo: :environment do
    abort "opini:demo hanya boleh dijalankan di development." unless Rails.env.development?

    require "fileutils"
    covers_dir = Rails.public_path.join("uploads/opini-demo") # /public/uploads/* di-gitignore
    FileUtils.mkdir_p(covers_dir)

    authors = User.where(registered: true).order(:id).limit(4).to_a
    abort "Tidak ada user. Jalankan bin/setup / db:seed dulu." if authors.empty?
    missing = Opini::Channels.slugs - Tag.where(name: Opini::Channels.slugs).pluck(:name)
    abort "Kanal belum ada (#{missing.join(', ')}). Jalankan bin/rails opini:setup." if missing.any?

    palette = %w[#1d4ed8 #b45309 #047857 #7c3aed #be123c #0e7490]
    body = <<~MD
      Paragraf pembuka yang cukup panjang untuk menguji lebar baris, jarak antarparagraf, dan ritme baca pada layar lebar maupun ponsel. Esai opini yang baik mengajak pembaca berpikir, bukan sekadar membaca.

      ## Sub-judul tingkat dua

      Teks kedua membahas argumen utama dengan kalimat yang agak panjang supaya terlihat bagaimana pembungkus baris bekerja pada kolom sekitar tujuh ratus piksel.

      > Kutipan penting ditampilkan dengan garis aksen di sisi kiri dan huruf miring.

      ### Sub-judul tingkat tiga

      - Butir pertama daftar
      - Butir kedua, sedikit lebih panjang dari yang pertama
      - Butir ketiga

      Kode sebaris `contoh_kode` dan blok:

      ```ruby
      puts "Halo, pembaca" * 3
      ```

      Penutup yang merangkum gagasan dan mengajak pembaca berkomentar.
    MD

    rows = [
      ["Mengapa Harga Beras Terus Naik di Akhir Tahun", "ekonomi", true, "Rantai pasok, cuaca, dan kebijakan impor bertemu di meja makan kita."],
      ["Menimbang Kembali Sekolah Lima Hari", "opini", true, "Kebijakan yang tampak sederhana ternyata menyentuh keluarga, guru, dan desa."],
      ["Kecerdasan Buatan di Ruang Redaksi Kecil", "teknologi", true, nil],
      ["Pasar Malam dan Ingatan Kota", "budaya", false, "Cerita tentang lampu bohlam, kembang gula, dan kota yang berubah."],
      ["Jalan Kaki Pagi: Obat Murah yang Sering Dilupakan", "kesehatan", true, "Tiga puluh menit sehari, tanpa alat, tanpa biaya."],
      ["Dua Hari di Dataran Tinggi Dieng", "perjalanan", false, nil],
      ["Mengapa Kita Masih Menonton Sinetron", "hiburan", true, "Bukan soal selera: soal kebiasaan, waktu luang, dan rasa memiliki."],
      ["Tentang Gotong Royong di Era Grup WhatsApp", "humaniora", false, "Solidaritas pindah ke layar, tetapi apakah maknanya ikut berubah?"],
      ["Anggaran Daerah dan Pertanyaan yang Tak Pernah Ditanyakan", "nasional", true, "Angka-angka APBD terbuka, tetapi jarang dibaca warganya."],
      ["Judul Sangat Panjang untuk Menguji Pemotongan Baris pada Kartu Daftar Utama Beranda Portal Opini Warga yang Terus Bertambah Panjang", "opini", true, "Ringkasan pendek."],
    ]

    rows.each_with_index do |(title, channel, cover, description), index|
      next if Article.exists?(title: title)

      cover_url = nil
      if cover
        color = palette[index % palette.size]
        svg = <<~SVG.delete("\n")
          <svg xmlns="http://www.w3.org/2000/svg" width="1000" height="563" viewBox="0 0 1000 563">
          <rect width="1000" height="563" fill="#{color}"/>
          <circle cx="780" cy="140" r="220" fill="#fff" opacity=".12"/>
          <rect x="80" y="380" width="520" height="14" fill="#fff" opacity=".5"/></svg>
        SVG
        file = covers_dir.join("cover-#{index + 1}.svg")
        File.write(file, svg)
        cover_url = "#{ENV.fetch('OPINI_DEMO_HOST', 'http://localhost:3000')}/uploads/opini-demo/#{file.basename}"
      end

      author = authors[index % authors.size]
      front = ["---", "title: #{title}", "published: true", ("description: #{description}" if description),
               "tags: #{channel}, #{index.even? ? 'komunitas' : 'analisis'}", ("cover_image: #{cover_url}" if cover_url),
               "---", "", body].compact.join("\n")
      article = Article.create!(user: author, body_markdown: front, opini_kind: "opini")
      article.update_columns(
        score: 50 - (index * 3), public_reactions_count: (index * 7) % 23, comments_count: (index * 3) % 9,
        published_at: (index * 5).hours.ago, main_image: cover_url
      )
      puts "dibuat: #{article.path}"
    end

    # --- F4: profil penulis, sorotan, keterangan cover, draf ---
    profiles = [
      { summary: "Jurnalis ekonomi lepas. Menulis soal harga pangan, UMKM, dan kebijakan daerah.",
        location: "Bandung", employment_title: "Jurnalis lepas", website_url: "https://example.com/dina" },
      { summary: "Guru SMA dan pengamat pendidikan. Percaya sekolah yang baik dimulai dari ruang kelas yang didengar.",
        location: "Yogyakarta", employment_title: "Guru dan penulis opini" },
      { summary: "Pejalan, pengamat budaya populer, penikmat pasar malam.",
        location: "Medan", employment_title: "Penulis perjalanan" },
    ]
    authors.first(profiles.size).zip(profiles).each do |user, attrs|
      profile = user.profile || user.create_profile!
      title = attrs.delete(:employment_title)
      profile.update!(attrs.merge(data: profile.data.merge("employment_title" => title)))
      puts "profil diisi: /#{user.username}"
    end

    captions = {
      "Mengapa Harga Beras Terus Naik di Akhir Tahun" => "Foto: Dina Pratiwi / Dokumentasi pribadi",
      "Menimbang Kembali Sekolah Lima Hari" => "Ilustrasi: Redaksi",
      "Kecerdasan Buatan di Ruang Redaksi Kecil" => "Sumber gambar: Arsip DikabarinAja"
    }
    captions.each { |title, caption| Article.where(title: title).where(main_image_caption: nil).update_all(main_image_caption: caption) }
    featured_titles = rows.first(6).map(&:first).first(5)
    Article.where(title: featured_titles).where(featured: false).update_all(featured: true)

    draft_title = "Draf: Catatan tentang Literasi Digital Warga"
    unless Article.exists?(title: draft_title)
      # Tanpa front matter => dibuka di editor v2 (kolom terpisah), seperti artikel dari form tulis.
      draft = Article.create!(user: authors.first, title: draft_title, body_markdown: body, published: false,
                              tag_list: "humaniora")
      draft.update_columns(curator_note: "Mohon cek angka literasi di paragraf kedua sebelum terbit.")
      puts "draf dibuat: #{draft.path}/edit"
    end

    %i[opini_home opini_article opini_editor opini_profile].each { |flag| FeatureFlag.enable(flag) }
    puts "Flag opini_home, opini_article, opini_editor & opini_profile dinyalakan (dev). Selesai."
    puts "Penulis demo: #{authors.first(3).map { |u| "/#{u.username}" }.join(', ')}"
  end
end
# rubocop:enable Metrics/BlockLength, Layout/LineLength
