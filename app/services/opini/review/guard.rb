module Opini
  module Review
    # Fork Opini Portal (F7a): pemeriksaan bersama untuk service aksi peninjau.
    # Urutan kunci di semua aksi: baris artikel dulu, lalu baris review (sama dengan jalur simpan artikel →
    # Submit), untuk mencegah deadlock dan penimpaan oleh simpanan penulis yang berbarengan.
    module Guard
      module_function

      # @return [Symbol, nil] kode galat pertama, nil bila lolos
      def reviewer_check(reviewer, article, review, digest)
        return :forbidden unless Opini::Review.can_review?(reviewer, article)
        return :not_pending unless review&.menunggu_tinjauan?

        :stale if digest.present? && digest != Opini::Review.digest(Article.find(article.id))
      end

      # @return [Opini::Review::Result, nil] hasil gagal bila alasan/catatan tidak sah
      def feedback_check(reason_codes, note, internal_note = nil)
        return Result.failure(:invalid_reasons) unless Reasons.valid?(reason_codes)

        length = note.to_s.strip.length
        if length < MIN_NOTE
          return Result.failure(:note_too_short, I18n.t("opini.review.errors.note_too_short", min: MIN_NOTE))
        end

        max = Opini::ArticleReviewEvent::MAX_NOTE
        return if length <= max && internal_note.to_s.strip.length <= max

        Result.failure(:note_too_long, I18n.t("opini.review.errors.note_too_long", max: max))
      end

      def failure(code)
        Result.failure(code)
      end
    end
  end
end
