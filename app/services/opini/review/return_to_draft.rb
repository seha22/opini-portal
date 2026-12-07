module Opini
  module Review
    # Fork Opini Portal (F7a; dipakai layar "Dilaporkan" F7c): menurunkan artikel terbit ke draf lewat
    # `Articles::Unpublish` lalu membuka review `perlu_revisi`. Selama review terbuka, penerbitan ulang
    # oleh penulis selalu masuk antrean (lihat Opini::Review.exempt?). Cabut status lulus hanya oleh staf.
    module ReturnToDraft
      module_function

      # @return [Opini::Review::Result]
      def call(reviewer, article, reason_codes:, note:, internal_note: nil, revoke_trust: false, reported_only: false)
        reason_codes = Array(reason_codes).map(&:to_s)
        invalid = Guard.feedback_check(reason_codes, note, internal_note)
        return invalid if invalid

        event = nil
        result = article.with_lock do
          next Result.failure(:forbidden) unless Opini::Review.can_review?(reviewer, article)
          next Result.failure(:forbidden) if revoke_trust && !Opini::Review.staff?(reviewer)
          next Result.failure(:not_published) unless article.published?
          if reported_only && (!Opini::Review.enabled? || !Reported.pending?(article))
            next Result.failure(:no_pending_report)
          end

          unpublish!(article)
          review = open_review!(reviewer, article)
          event = Opini::ArticleReviewEvent.create!(article_review: review, article_id: article.id, actor: reviewer,
                                                    kind: "dikembalikan_ke_draf", round: review.round,
                                                    reason_codes: reason_codes, note: note.to_s.strip,
                                                    internal_note: internal_note.presence)
          Trust.revoke!(article.user, actor: reviewer, article: article, review: review) if revoke_trust
          Result.ok(review)
        end
        Notifier.enqueue(event) if result.success? # F7b
        result
      rescue Approve::Failed => e
        e.result
      rescue RateLimitChecker::LimitReached
        Result.failure(:rate_limited)
      end

      def unpublish!(article)
        updated = Articles::Unpublish.call(article.user, article)
        return if updated.success && !article.published

        raise Approve::Failed, Result.failure(:unpublish_failed,
                                              I18n.t("opini.review.errors.unpublish_failed",
                                                     errors: article.errors.full_messages.to_sentence))
      end

      def open_review!(reviewer, article)
        review = Opini::ArticleReview.lock.find_or_initialize_by(article_id: article.id)
        review.assign_attributes(author_id: article.user_id, state: "perlu_revisi", reviewer: reviewer,
                                 reviewed_at: Time.current, channel: Opini::Review.channel_for(article),
                                 requested_published_at: nil, content_digest: Opini::Review.digest(article))
        review.submitted_at ||= Time.current
        review.save!
        review
      end
    end
  end
end
