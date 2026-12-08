module Opini
  module Review
    # Fork Opini Portal (F7a): keputusan peninjau yang mengembalikan tulisan ke penulis dengan alasan
    # dan catatan (Perlu Revisi / Tolak). Artikel tetap draf.
    module FeedbackDecision
      module_function

      def call(state, reviewer, article, reason_codes:, note:, internal_note: nil, digest: nil)
        reason_codes = Array(reason_codes).map(&:to_s)
        invalid = Guard.feedback_check(reason_codes, note, internal_note)
        return invalid if invalid

        event = nil
        result = ApplicationRecord.transaction do
          locked_article = Article.lock.find(article.id)
          review = Opini::ArticleReview.lock.find_by(article_id: article.id)
          code = Guard.reviewer_check(reviewer, locked_article, review, digest)
          next Guard.failure(code) if code

          review.update!(state: state, reviewer: reviewer, reviewed_at: Time.current)
          event = Opini::ArticleReviewEvent.create!(article_review: review, article_id: article.id, actor: reviewer,
                                                    kind: state, round: review.round, reason_codes: reason_codes,
                                                    note: note.to_s.strip, internal_note: internal_note.presence)
          Result.ok(review)
        end
        if result.success?
          Notifier.enqueue(event) # F7b
          ReviewerNotifier.mark_read(article.id) # F7d: item keluar dari antrean, lonceng peninjau ditandai dibaca
        end
        result
      end
    end
  end
end
