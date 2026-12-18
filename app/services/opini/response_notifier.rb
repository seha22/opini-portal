module Opini
  module ResponseNotifier
    ACTION = "OpiniResponse".freeze

    module_function

    # Article saves hold the row lock, including saves made by editorial approval.
    def after_save(article)
      if article.saved_change_to_published == [true, false]
        Notification.where(notifiable: article, action: ACTION).delete_all
        return
      end

      return unless article.published? && article.opini_responds_to_id && ArticleKinds.enabled?
      return if previously_public?(article)

      if article.scheduled?
        schedule(article)
      elsif article.saved_change_to_published? || article.saved_change_to_published_at?
        deliver(article)
      end
    end

    def previously_public?(article)
      prior_date = article.published_at_before_last_save
      prior_date && !prior_date.future? &&
        (article.published_before_last_save || article.nth_published_by_author_before_last_save.to_i.positive?)
    end

    # Re-enroll future responses that were scheduled before the feature was deployed.
    def schedule_pending
      return 0 unless ArticleKinds.enabled?

      pending = Article.full_posts.where(published: true, published_at: Time.current..)
        .where.not(opini_responds_to_id: nil)
      count = 0
      pending.find_each do |article|
        schedule(article)
        count += 1
      end
      count
    end

    def schedule(article)
      id = article.id
      published_at = article.published_at
      ActiveRecord.after_all_transactions_commit do
        ResponseNotifyWorker.perform_at(published_at.to_f.ceil, id, published_at.utc.iso8601(6))
      rescue StandardError => e
        Rails.error.report(e, context: { article_id: id })
      end
    end

    # Called under the article row lock, in the same transaction as its delivery marker.
    def deliver(article)
      author = article.user
      return unless ArticleKinds.enabled? && author && ArticleKinds.public_article?(article, author)
      return if article.context_notifications.exists?(action: ACTION)

      recipient_id = ArticleKinds.public_origin(article.opini_responds_to_id)&.user_id
      if recipient_id && recipient_id != author.id && !UserBlock.blocking?(recipient_id, author.id)
        data = { user: Notifications.user_data(author), article: Notifications.article_data(article) }
        Notification.create!(user_id: recipient_id, notifiable: article, action: ACTION,
                             subforem_id: article.subforem_id, json_data: data)
      end
      article.context_notifications.create!(action: ACTION)
    end
  end
end
