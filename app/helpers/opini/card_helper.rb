module Opini
  # Kartu artikel bergaya berita (F3). Semua keluaran bebas data per-pengguna sehingga
  # aman di fragment cache bersama (edge cache hanya vary X-Loggedin).
  module CardHelper
    VARIANTS = %w[large list compact].freeze
    HEX_COLOR = /\A#\h{3,8}\z/
    # Dimensi atribut width/height (rasio 16:9) per varian; CSS yang menentukan ukuran tampil.
    COVER_SIZES = { "large" => [1000, 563], "list" => [480, 270] }.freeze
    RELATIVE_WINDOW = 1.day

    # Merender kartu untuk banyak artikel; badge kanal dihitung dari satu query tag.
    # eager_first (UX6): kartu pertama dimuat langsung (loading eager + fetchpriority high) karena sering menjadi
    # elemen LCP (profil, kanal); kartu lain tetap lazy.
    def opini_render_cards(stories, variant: "list", heading: 3, numbered: false, eager_first: false)
      tags_by_name = Opini::Channels.tags.index_by(&:name)
      labels = Opini::Curation.labels_for(stories.to_a) # Fork Opini Portal (F8): satu query untuk seluruh daftar
      safe_join(
        stories.each_with_index.map do |story, index|
          render "opini/articles/card",
                 story: story, variant: opini_card_variant(variant), heading: heading,
                 badge: opini_channel_badge(story, tags_by_name), rank: (index + 1 if numbered),
                 labels: labels[story.id], eager: eager_first && index.zero?
        end,
      )
    end

    # Atribut width/height logo header dari rasio tersimpan ("w / h"); kosong bila rasio belum diketahui.
    # CSS (.site-logo__img) tetap menentukan ukuran tampil; atribut hanya mencadangkan ruang (cegah CLS).
    def opini_logo_size_attributes(ratio = Settings::General.resized_logo_aspect_ratio)
      width, height = ratio.to_s.scan(/\d+/).map(&:to_i)
      return {} unless width&.positive? && height&.positive?

      { width: width, height: height }
    end

    def opini_card_variant(variant)
      VARIANTS.include?(variant.to_s) ? variant.to_s : "list"
    end

    # { iso:, label: } — "3 jam lalu" untuk <24 jam, selain itu tanggal singkat ("5 Des 2026").
    def opini_card_time(story, now: Time.current)
      time = story.published_at || story.created_at
      return if time.blank?

      label =
        if time > now - RELATIVE_WINDOW && time <= now
          t("views.opini.card.ago", distance: time_ago_in_words(time))
        else
          I18n.l(time.to_date, format: t("views.opini.card.date_format"))
        end
      { iso: time.utc.iso8601, label: label }
    end

    def opini_reading_minutes(story)
      story.reading_time.to_i.clamp(1, 999)
    end

    def opini_safe_hex(value)
      value if value.to_s.match?(HEX_COLOR)
    end

    # Gaya sebaris untuk fallback cover: warna kanal (atau netral bila tak ada).
    def opini_cover_fallback_style(badge)
      bg = opini_safe_hex(badge && badge[:bg])
      fg = opini_safe_hex(badge && badge[:fg])
      return if bg.blank? || fg.blank?

      "--opini-fallback-bg: #{bg}; --opini-fallback-fg: #{fg};"
    end

    def opini_cover_fallback_initial(badge, story)
      source = badge ? badge[:name] : community_name
      (source.presence || story.title).to_s.strip[0].to_s.upcase
    end

    def opini_author_name(user)
      user&.name.presence || user&.username
    end
  end
end
