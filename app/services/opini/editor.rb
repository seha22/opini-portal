module Opini
  # Editor tulis v2 yang disesuaikan (F4). Toggle lewat Feature Flag :opini_editor
  # (admin > Feature Flags); default mati => editor bawaan Forem utuh.
  module Editor
    FLAG = :opini_editor
    MAX_CAPTION = 200
    MAX_LEAD = 200
    MAX_CURATOR_NOTE = 500
    MAX_EXTRA_TAGS = Article::MAX_TAG_LIST_SIZE - 1

    def self.enabled?
      FeatureFlag.enabled?(FLAG)
    end

    # Keputusan produk: saat flag aktif semua penulis memakai editor rich v2 (preferensi
    # Users::Setting#editor_version diabaikan, tidak diubah). Flag mati => nil => perilaku upstream.
    def self.forced_version
      "v2" if enabled?
    end

    # JSON `data-article` untuk editor v2. Sama dengan article.to_json(options) kecuali body_markdown
    # (lihat body_for_v2_editor). Hanya dipakai saat flag aktif.
    def self.article_json(article, options)
      article.as_json(options).merge("body_markdown" => body_for_v2_editor(article)).to_json
    end

    # Editor v2 punya kolom judul/tag sendiri; kolom artikel sudah diisi dari front matter saat simpan
    # (Article#evaluate_front_matter). Maka untuk artikel ber-front-matter yang valid kirim hanya isinya,
    # tanpa blok YAML. Parse gagal / tanpa judul di YAML => body dikirim apa adanya. Tidak menulis ke DB.
    def self.body_for_v2_editor(article)
      body = article.body_markdown
      return body if body.blank?

      fixed = MarkdownProcessor::Fixer::FixAll.call(body)
      parsed = ContentRenderer.front_matter_parser.call(fixed)
      front_matter = parsed.front_matter
      return body unless front_matter.is_a?(Hash) && front_matter["title"].present?

      parsed.content.to_s.sub(/\A\s*\n/, "")
    rescue Psych::Exception, ContentRenderer::ContentParsingError
      body
    end

    # Nilai atribut data-opini-editor di _v2_form; nil saat flag mati (atribut tidak dirender, data-article
    # bawaan tidak berubah). Hanya dirender di halaman tulis/sunting milik penulis, jadi `article.curator_note`
    # (catatan pribadi untuk kurator) hanya sampai ke penulisnya sendiri.
    def self.view_config(article)
      return unless enabled?

      {
        article: article_extras(article),
        channels: channels,
        limits: { caption: MAX_CAPTION, lead: MAX_LEAD, curator_note: MAX_CURATOR_NOTE, extra_tags: MAX_EXTRA_TAGS },
        labels: I18n.t("views.opini.editor")
      }
    end

    # Kolom artikel yang hanya dikenal editor Opini: keterangan cover, catatan kurator, lead tulisan penulis.
    def self.article_extras(article)
      { main_image_caption: article.main_image_caption, curator_note: article.curator_note,
        description: manual_lead(article) }
    end
    private_class_method :article_extras

    # 9 kanal; nama tampilan dari Tag#pretty_name, fallback ke definisi kanonik.
    def self.channels
      by_slug = Opini::Channels.tags.index_by(&:name)
      Opini::Setup::CHANNELS.map do |channel|
        { slug: channel[:slug], name: by_slug[channel[:slug]]&.pretty_name.presence || channel[:name] }
      end
    end

    # Teks polos: HTML dibuang (termasuk isi script/style), spasi dirapikan.
    def self.plain_text(value, keep_newlines: false)
      fragment = Nokogiri::HTML.fragment(value.to_s)
      fragment.css("script, style").each(&:remove)
      text = fragment.text.tr("\r", "")
      text = keep_newlines ? text.gsub(/[ \t]+/, " ").gsub(/\n{3,}/, "\n\n").strip : text.squish
      text.presence
    end

    # Forem mengisi `description` otomatis dari awal tulisan bila kosong. Lead yang ditampilkan di
    # input hanyalah yang tampaknya ditulis penulis, bukan hasil otomatis.
    def self.manual_lead(article)
      lead = article.description.to_s
      return if lead.blank? || auto_lead?(article, lead)

      lead
    end

    def self.auto_lead?(article, lead)
      return true if lead == article.processed_description

      prefix = lead.delete_suffix("...").delete_suffix("…").squish
      article.body_text.to_s.squish.start_with?(prefix)
    end
    private_class_method :auto_lead?
  end
end
