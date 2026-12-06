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

    def opini_author_bio(user)
      user.profile&.summary.presence
    end
  end
end
