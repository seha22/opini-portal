module Opini
  class ResponseNotifyWorker
    include Sidekiq::Job

    sidekiq_options queue: :medium_priority

    def perform(article_id, scheduled_at)
      Article.transaction do
        article = Article.lock.find_by(id: article_id)
        next unless article&.published_at&.utc&.iso8601(6) == scheduled_at

        ResponseNotifier.deliver(article)
      end
    end
  end
end
