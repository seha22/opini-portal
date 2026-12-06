module Opini
  # Cuplikan teks polos untuk kartu & meta: description bila ada, bila kosong
  # potongan paragraf awal body. Hasil berupa teks (tanpa HTML); view tetap meng-escape.
  module Excerpt
    DEFAULT_LENGTH = 180
    OMISSION = "…".freeze

    def self.for(article, length: DEFAULT_LENGTH)
      text = article.description.to_s.then { |value| plain(value) }
      text = body_text(article.processed_html, length) if text.blank?
      text.truncate(length, separator: " ", omission: OMISSION)
    end

    def self.plain(html)
      fragment = Nokogiri::HTML.fragment(html.to_s)
      fragment.css("script, style").each(&:remove)
      fragment.text.squish
    end
    private_class_method :plain

    # Hanya <p> (bukan kode/heading/keterangan), berhenti setelah cukup panjang.
    def self.body_text(html, length)
      return "" if html.blank?

      fragment = Nokogiri::HTML.fragment(html)
      fragment.css("script, style, pre, figure, blockquote").each(&:remove)
      text = +""
      fragment.css("p").each do |paragraph|
        chunk = paragraph.text.squish
        next if chunk.blank?

        text << " " if text.present?
        text << chunk
        break if text.length >= length
      end
      text
    end
    private_class_method :body_text
  end
end
