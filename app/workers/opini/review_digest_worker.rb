module Opini
  # Fork Opini Portal (F7): pilih peninjau yang perlu menerima ringkasan harian.
  class ReviewDigestWorker
    include Sidekiq::Job

    sidekiq_options queue: :low_priority

    def perform
      return unless Opini::Review.enabled? && Opini::ArticleReview.pending.exists?

      eligible_users.find_each do |user|
        next unless Opini::Review.reviewer?(user) && Opini::Review::Queue.pending(user).exists?

        Opini::ReviewMailer.with(user: user).ringkasan_harian.deliver_later
      end
    end

    private

    def eligible_users
      candidates = User.joins(:roles).where(roles: { name: [*Opini::Review::STAFF_ROLES, "tag_moderator"] })
      candidates.where.not(confirmed_at: nil).where.not(email: [nil, ""]).distinct
    end
  end
end
