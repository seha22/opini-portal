module Opini
  # Halaman baca artikel (F3): meta/OG, tautan berbagi, dan potongan tampilan.
  # Tanpa data per-pengguna (halaman artikel di-cache di edge, vary X-Loggedin).
  module ReadingHelper
    META_DESCRIPTION_LENGTH = 200

    # description artikel; bila kosong, potongan body; bila tetap kosong, deskripsi umum.
    def opini_meta_description(article)
      Opini::Excerpt.for(article, length: META_DESCRIPTION_LENGTH).presence ||
        t("views.articles.meta.description")
    end

    # URL absolut gambar OG: cover artikel -> gambar sosial situs -> logo situs.
    def opini_og_image_url(article)
      candidate = [article.main_image, Settings::General.main_social_image, Settings::General.logo_png]
        .detect(&:present?)
      return if candidate.blank?

      candidate.start_with?("/") ? app_url(candidate) : candidate
    end

    def opini_whatsapp_url(article)
      text = t("views.opini.article.share.whatsapp_text", title: article.title, url: article_url(article))
      "https://wa.me/?text=#{ERB::Util.url_encode(text)}"
    end

    # Fork Opini Portal (UX4, T-03): dek di bawah judul. Hanya description yang ditulis penulis;
    # Forem mengisi description otomatis dari awal body (Article#processed_description, dipotong ~104 karakter
    # + "...") atau "Tulisan oleh <nama>" bila body kosong. Deteksi otomatis: description (tanpa elipsis akhir,
    # spasi dinormalkan) adalah awalan teks body, atau sama dengan kalimat cadangan. Mengembalikan teks polos
    # atau nil (view tetap meng-escape).
    def opini_article_dek(article)
      dek = article.description.to_s.squish
      return if dek.blank?

      stem = dek.sub(/(\.\.\.|…)\z/, "").strip
      body = article.body_text.to_s.squish
      return if stem.blank? || body.start_with?(stem)

      fallbacks = I18n.available_locales.map do |loc|
        I18n.t("models.article.a_post_by", user_name: article.user.name, locale: loc)
      end
      return if fallbacks.include?(dek)

      dek
    end

    # Fork Opini Portal (UX4, T-04): "Diperbarui" hanya bila disunting > 1 jam setelah terbit.
    UPDATED_MIN_GAP = 1.hour

    def opini_show_updated?(article)
      should_show_updated_on?(article) && article.edited_at - article.published_at > UPDATED_MIN_GAP
    end

    def opini_updated_label(article)
      return unless opini_show_updated?(article)

      time = article.edited_at
      date = tag.time(I18n.l(time, format: t("views.opini.card.date_format")), datetime: time.utc.iso8601)
      t("views.opini.article.updated_html", date: date)
    end

    # Fork Opini Portal (UX4, T-05): [{ name:, url: }]; url nil = halaman saat ini (tidak ditautkan di HTML).
    def opini_breadcrumb_items(article)
      items = [{ name: t("views.opini.article.breadcrumb.home"), url: app_url("/") }]
      slug = Opini::Channels.channel_for(article)
      if slug
        tag_record = Opini::Channels.tags.detect { |channel| channel.name == slug }
        items << { name: tag_record&.pretty_name.presence || slug, url: app_url(tag_path(slug)) }
      end
      items << { name: article.title, url: nil }
    end

    def opini_breadcrumb_json_ld(article, items)
      {
        "@context" => "https://schema.org",
        "@type" => "BreadcrumbList",
        "itemListElement" => items.each_with_index.map do |item, index|
          { "@type" => "ListItem", "position" => index + 1, "name" => item[:name],
            "item" => item[:url] || article_url(article) }
        end
      }
    end

    # Fork Opini Portal (UX4, UX-05c): tombol bagikan jejaring (WhatsApp dan Salin tautan dirender terpisah).
    def opini_share_networks(article)
      url = ERB::Util.url_encode(article_url(article))
      title = ERB::Util.url_encode(article.title)
      [
        { key: "x", href: "https://x.com/intent/post?text=#{title}&url=#{url}" },
        { key: "facebook", href: "https://www.facebook.com/sharer/sharer.php?u=#{url}" },
        { key: "linkedin", href: "https://www.linkedin.com/sharing/share-offsite/?url=#{url}" },
      ]
    end

    def opini_author_bio(user)
      user.profile&.summary.presence
    end

    ALT_MAX_LENGTH = 125

    # Fork Opini Portal (Sprint 1B): isi alt gambar kosong/hilang di body artikel saat render (isi database
    # tidak diubah). Prioritas: figcaption pada <figure> induk, selain itu judul artikel. Alt yang sudah ada
    # tidak ditimpa. HTML masuk sudah disanitasi Forem; hasilnya string biasa (pemanggil tetap memakai
    # html_safe seperti semula) dan nilai alt di-escape oleh serializer Nokogiri. Murah: tanpa "<img" atau
    # tanpa gambar beralt kosong, string asli dikembalikan apa adanya (objek yang sama).
    def opini_fill_image_alts(html, title)
      return html if html.blank? || html.exclude?("<img")

      fragment = Nokogiri::HTML.fragment(html)
      blank_images = fragment.css("img").select { |img| img["alt"].to_s.strip.empty? }
      return html if blank_images.empty?

      fallback = title.to_s.squish.truncate(ALT_MAX_LENGTH)
      changed = false
      blank_images.each do |img|
        alt = opini_image_caption(img).presence || fallback
        next if alt.blank?

        img["alt"] = alt
        changed = true
      end
      changed ? fragment.to_html : html
    end

    def opini_image_caption(img)
      figure = img.ancestors("figure").first
      caption = figure&.at_css("figcaption")&.text.to_s.squish
      caption.truncate(ALT_MAX_LENGTH) if caption.present?
    end
  end
end
