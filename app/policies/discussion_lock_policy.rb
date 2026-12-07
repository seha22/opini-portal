class DiscussionLockPolicy < ApplicationPolicy
  PERMITTED_ATTRIBUTES = %i[article_id notes reason].freeze

  # Fork Opini Portal (F5b): moderator kanal resmi (flag :opini_channel_mod) untuk artikel kanalnya.
  def create?
    return false if user.spam_or_suspended?

    user_author? || user_any_admin? || Opini::ChannelModeration.allowed?(user, Article.find_by(id: record.article_id))
  end

  def destroy?
    return false if user.spam_or_suspended?

    user_author? || user_any_admin? || Opini::ChannelModeration.allowed?(user, record.article)
  end

  def permitted_attributes
    PERMITTED_ATTRIBUTES
  end

  private

  def user_author?
    record.locking_user_id == user.id
  end
end
