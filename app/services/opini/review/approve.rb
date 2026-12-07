module Opini
  module Review
    # Fork Opini Portal (F7a): menyetujui tulisan yang menunggu tinjauan.
    #
    # Terbit lewat `Articles::Updater` (dengan `opini_review_bypass`), sehingga callback model, Sidekiq job,
    # PublishWorker (notifikasi pengikut/mention/Slack), spam handler, dan onboarding berjalan persis
    # seperti terbit biasa. Jadwal pilihan penulis dipakai bila masih di masa depan.
    module Approve
      Failed = Class.new(StandardError) do
        attr_reader :result

        def initialize(result)
          @result = result
          super(result.message)
        end
      end

      module_function

      # @return [Opini::Review::Result]
      def call(reviewer, article, digest: nil, feature: false)
        event = nil
        result = ApplicationRecord.transaction do
          article.reload(lock: true) # urutan kunci: artikel lalu review (lihat Guard)
          review = Opini::ArticleReview.lock.find_by(article_id: article.id)
          code = Guard.reviewer_check(reviewer, article, review, digest)
          next Guard.failure(code) if code

          publish!(article, review)
          article.update!(featured: true) if feature
          review.update!(state: "disetujui", reviewer: reviewer, reviewed_at: Time.current)
          event = Opini::ArticleReviewEvent.create!(article_review: review, article_id: article.id, actor: reviewer,
                                                    kind: "disetujui", round: review.round)
          Result.ok(review)
        end
        if result.success?
          Notifier.enqueue(event) # F7b
          graduate(article.user)
        end
        result
      rescue Failed => e
        e.result
      rescue RateLimitChecker::LimitReached
        Result.failure(:rate_limited)
      ensure
        article.opini_review_bypass = nil
      end

      # Persetujuan sudah ter-commit; kegagalan graduasi tidak boleh membuatnya tampak gagal.
      def graduate(user)
        Trust.maybe_graduate!(user)
      rescue StandardError => e
        Rails.logger.error("[opini:review] graduasi gagal untuk user #{user&.id}: #{e.class}: #{e.message}")
      end

      def publish!(article, review)
        requested = review.requested_published_at
        published_at = requested&.future? ? requested : Time.current
        article.opini_review_bypass = true
        updated = Articles::Updater.call(article.user, article, { published: true, published_at: published_at })
        # Front matter `published: false` (penulis menyunting di editor v1 saat menunggu) menang atas parameter.
        return if updated.success && article.published

        errors = article.errors.full_messages.presence || [I18n.t("opini.review.errors.not_pending")]
        raise Failed, Result.failure(:publish_failed,
                                     I18n.t("opini.review.errors.publish_failed", errors: errors.to_sentence))
      end
    end
  end
end
