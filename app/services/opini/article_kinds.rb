module Opini
  module ArticleKinds
    FLAG = :opini_article_kinds
    KINDS = %w[opini fakta pengalaman fiksi].freeze
    FIELDS = %i[opini_kind opini_sources opini_unverified opini_responds_to_id].freeze
    MAX_SOURCES = 20
    MAX_SOURCE_LENGTH = 500
    REPLY_LIMIT = 5
    SURROGATE_KEY = "opini-article-kinds".freeze
    EDGE_TTL = 60

    module_function

    def enabled?
      FeatureFlag.enabled?(FLAG)
    end

    def permitted_fields(article: nil, type: nil)
      return [] unless enabled?

      full_post = if type.nil?
                    article.nil? || article.full_post?
                  else
                    Article.type_for_attribute("type_of").cast(type) == "full_post"
                  end
      full_post ? FIELDS : []
    end

    def flag_line
      return "flag #{FLAG}: nyala" if enabled?

      "flag #{FLAG}: mati#{' (belum dibuat)' unless FeatureFlag.exist?(FLAG)}"
    end

    def public_articles
      Article.published.full_posts.where(archived: [false, nil], marked_as_spam_at: nil)
        .where.not(user_id: User.with_role(:spam).select(:id))
    end

    def public_article?(article, user)
      article.full_post? && article.published? && article.published_at && !article.scheduled? &&
        !article.archived? && !article.marked_as_spam? && !user.spam?
    end

    def public_origin(id)
      return unless valid_id?(id)

      public_articles.select(:id, :title, :path, :user_id).find_by(id: id)
    end

    def valid_id?(id)
      id.to_s.match?(/\A[1-9][0-9]{0,18}\z/) && id.to_i <= 9_223_372_036_854_775_807
    end

    def discussion(article, user)
      origin = public_origin(article.opini_responds_to_id)
      return { origin: origin, can_respond: false, replies: [], total: 0 } unless public_article?(article, user)

      scope = public_articles.where(opini_responds_to_id: article.id)
      recent = scope.order(published_at: :desc, id: :desc).limit(REPLY_LIMIT)
        .select(:id, :title, :path, :user_id, :published_at).preload(:user).to_a
      total = recent.size < REPLY_LIMIT ? recent.size : scope.count
      { origin: origin, can_respond: true, replies: recent, total: total }
    end

    def discussion_cache_keys(discussion)
      origin = discussion[:origin]
      author = origin&.user
      reply_keys = discussion[:replies].flat_map { |reply| [reply.record_key, reply.user.profile_identity_record_key] }
      [origin&.record_key, author&.record_key, author&.profile_identity_record_key, *reply_keys]
    end

    def purge_edges
      return if Rails.env.development?

      EdgeCache::PurgeByKey.call([SURROGATE_KEY, "main_app_home_page", "opini-home"], fallback_paths: ["/"])
    end

    def editor_config(article, source_id: nil)
      origin_id = article.opini_responds_to_id
      origin = public_origin(article.new_record? ? source_id : origin_id)
      {
        kind: article.opini_kind,
        sources: article.opini_sources,
        unverified: article.opini_unverified,
        origin: editor_origin(origin_id, origin),
        options: I18n.t("opini.kinds.options"),
        labels: I18n.t("opini.kinds.editor")
      }
    end

    def editor_origin(id, origin)
      return { id: origin.id.to_s, title: origin.title } if origin

      { id: id.to_s } if id
    end
  end
end
