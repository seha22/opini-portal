module Opini
  module FollowingFeed
    def self.articles_for(reader, scope:)
      follows = Follow.where(follower: reader, blocked: false)
      author_ids = follows.where(followable_type: User.polymorphic_name).select(:followable_id)
      tag_follows = follows.where(followable_type: Tag.polymorphic_name)
      followed_tags = tag_follows.where(explicit_points: (0...)).select(:followable_id)
      hidden_tags = tag_follows.where(explicit_points: (...0)).select(:followable_id)

      blocked_ids = UserBlock.cached_blocked_ids_for_blocker(reader.id)
      scope.where(user_id: author_ids).or(scope.where(id: tagged_article_ids(followed_tags)))
        .where.not(user_id: blocked_ids).where.not(id: tagged_article_ids(hidden_tags))
    end

    def self.tagged_article_ids(tag_ids)
      ActsAsTaggableOn::Tagging.where(tag_id: tag_ids, taggable_type: Article.polymorphic_name, context: "tags")
        .where.not(taggable_id: nil).select(:taggable_id)
    end
    private_class_method :tagged_article_ids
  end
end
