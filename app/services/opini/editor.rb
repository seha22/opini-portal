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
