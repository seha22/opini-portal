module Opini
  # Fork Opini Portal (F7b): pembantu tampilan layar peninjau dan lencana status penulis.
  # Tanpa helper per-pengguna: pemanggil mengirim `viewer:` sebagai local.
  module ReviewHelper
    PREVIEW_TAGS = %w[table caption thead tbody tfoot tr th td figure figcaption details summary].freeze

    def opini_review_preview(html)
      sanitize(html, tags: self.class.sanitized_allowed_tags + PREVIEW_TAGS)
    end

    # "5 jam" / "3 hari" sejak `time`.
    def opini_review_age(time)
      hours = ((Time.current - time) / 1.hour).floor
      return t("opini.review.queue.age_hours", n: [hours, 1].max) if hours < 48

      t("opini.review.queue.age_days", n: hours / 24)
    end

    # Kelas pewarnaan baris berdasarkan SLA (hanya untuk antrean "menunggu").
    def opini_review_row_class(review)
      level = Opini::Review::Queue.age_level(review.submitted_at) if review.menunggu_tinjauan?
      ["opini-review__row", ("opini-review__row--#{level}" if level)].compact.join(" ")
    end

    def opini_review_tab_path(tab, channel)
      status = tab unless tab == Opini::Review::Queue::DEFAULT_TAB
      opini_reviews_path(status: status, tag: channel.presence)
    end

    # Nama tampilan kanal (Tag#pretty_name) dari slug; slug itu sendiri bila tidak dikenal/kosong.
    def opini_review_channel_name(slug)
      return t("opini.review.queue.no_channel") if slug.blank?

      names = RequestStore.fetch(:opini_review_channel_names) do
        Opini::Editor.channels.to_h { |channel| [channel[:slug], channel[:name]] }
      end
      names.fetch(slug, slug)
    end

    # Kelas lencana status (komponen c-indicator bawaan Forem).
    def opini_review_badge_class(status)
      variant = case status.to_s
                when "menunggu_tinjauan" then "info"
                when "perlu_revisi" then "warning"
                when "ditolak" then "danger"
                when "terbit", "disetujui" then "success"
                end
      ["c-indicator", ("c-indicator--#{variant}" if variant)].compact.join(" ")
    end
  end
end
