module Opini
  module Review
    # Fork Opini Portal (F7a): status "penulis lulus" = peran rolify `opini_trusted_writer` (bukan `trusted`
    # Forem, yang membuka Mod Center). Peran dibaca langsung dari DB.
    module Trust
      NOT_ELIGIBLE_ROLES = %w[limited warned suspended spam comment_suspended].freeze

      module_function

      def trusted?(user)
        Opini::Review.role_names(user).include?(TRUST_ROLE.to_s)
      end

      def eligible?(user)
        return false if user.created_at > MIN_ACCOUNT_AGE.ago
        return false if Opini::Review.role_names(user).intersect?(NOT_ELIGIBLE_ROLES)
        return false if Opini::ArticleReview.where(author_id: user.id, state: "disetujui").count < GRADUATION_COUNT

        !Opini::Review.recently_rejected?(user, REJECTION_WINDOW)
      end

      # Dipanggil setelah persetujuan. Idempoten. @return [Boolean] true bila peran baru diberikan.
      def maybe_graduate!(user)
        return false if user.nil? || trusted?(user) || !eligible?(user)

        latest = Opini::ArticleReview.where(author_id: user.id, state: "disetujui")
          .order(reviewed_at: :desc, id: :desc).first
        grant!(user, actor: nil, article: latest&.article, review: latest, notify: true)
      end

      # `notify: true` (graduasi otomatis, tombol "Percaya" peninjau) memberi tahu penulis; jalur massal
      # (rake grandfather) tidak.
      # @return [Boolean] true bila peran baru diberikan
      def grant!(user, actor:, article: nil, review: nil, notify: false)
        return false if trusted?(user)

        user.add_role(TRUST_ROLE)
        event = record_event(user, "trust_diberikan", actor, article, review)
        Notifier.enqueue(event) if notify
        true
      end

      # @return [Boolean] true bila peran dicabut
      def revoke!(user, actor:, article: nil, review: nil)
        return false unless trusted?(user)

        user.remove_role(TRUST_ROLE)
        record_event(user, "trust_dicabut", actor, article, review)
        true
      end

      # Penulis lama dengan >= min_published artikel full_post terbit (bukan spam/suspended).
      # @return [Integer] jumlah penulis yang baru diberi peran
      def grandfather!(min_published: 1)
        user_ids = Article.published.full_posts.group(:user_id)
          .having("COUNT(*) >= ?", min_published.to_i).pluck(:user_id)
        User.where(id: user_ids).find_each.count do |user|
          next false if Opini::Review.role_names(user).intersect?(Opini::Review::BLOCKED_ROLES)

          grant!(user, actor: nil)
        end
      end

      # Event butuh artikel; tanpa artikel apa pun (mis. grant manual akun baru) event dilewati.
      def record_event(user, kind, actor, article, review)
        article ||= Article.where(user_id: user.id).order(Arel.sql("published_at DESC NULLS LAST"), id: :desc).first
        return unless article

        Opini::ArticleReviewEvent.create!(article_review: review, article_id: article.id, actor: actor, kind: kind,
                                          round: review&.round)
      end
      private_class_method :record_event
    end
  end
end
