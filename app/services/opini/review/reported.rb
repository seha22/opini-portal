module Opini
  module Review
    # Fork Opini Portal (F7): antrean pascaterbit dari sinyal Forem dan riwayat keputusan F7.
    module Reported
      TAB = "dilaporkan".freeze
      REVIEWED = "laporan_ditinjau".freeze
      SIGNAL_WINDOW = 30.days

      module_function

      def page(viewer, channel: nil, page: 1)
        page = [page.to_i, 1].max
        per_page = Queue::PER_PAGE
        rows = scoped_articles(viewer, channel).select("articles.*", "review_signals.signal_count")
          .order(Arel.sql("review_signals.signal_count DESC, review_signals.latest_signal_at DESC, articles.id DESC"))
          .offset((page - 1) * per_page).limit(per_page + 1).to_a
        { articles: rows.first(per_page), next_page: (page + 1 if rows.size > per_page) }
      end

      def count(viewer)
        scoped_articles(viewer, nil).count
      end

      def pending?(article)
        flagged_articles(Article.published.where(id: article.id)).exists?
      end

      def mark_reviewed(reviewer, article)
        article.with_lock do
          next Result.failure(:forbidden) unless Opini::Review.enabled? && Opini::Review.can_review?(reviewer, article)
          next Result.failure(:no_pending_report) unless pending?(article)

          Opini::ArticleReviewEvent.create!(article: article, actor: reviewer, kind: REVIEWED)
          Result.ok
        end
      end

      def scoped_articles(viewer, channel)
        flagged_articles(Queue.apply_channel(Article.published, viewer, channel, article_table: "articles"))
      end

      def flagged_articles(articles)
        decisions = Opini::ArticleReviewEvent.where(kind: [REVIEWED, "dikembalikan_ke_draf"])
          .where("article_review_events.article_id = articles.id")
          .where("article_review_events.created_at >= review_signals.latest_signal_at")

        signals = [article_reports, legacy_reports, reaction_signals].map(&:to_sql).join(" UNION ALL ")
        articles.joins(<<~SQL.squish).where("NOT EXISTS (#{decisions.to_sql})")
          INNER JOIN (
            SELECT article_id, COUNT(*) AS signal_count, MAX(created_at) AS latest_signal_at
            FROM (#{signals}) AS signals
            GROUP BY article_id
          ) AS review_signals ON review_signals.article_id = articles.id
        SQL
      end

      def reaction_signals
        Reaction.article_vomits.valid_or_confirmed.where(created_at: SIGNAL_WINDOW.ago..)
          .select("reactable_id AS article_id", :created_at)
      end

      def open_reports
        FeedbackMessage.open_abuse_reports.where(category: FeedbackMessage::CATEGORIES - %w[bug listings])
      end

      def article_reports
        open_reports.where(reported_type: "Article").where.not(reported_id: nil)
          .select("reported_id AS article_id", :created_at)
      end

      def legacy_reports
        # Cocokkan path utuh di domain portal untuk laporan lama tanpa relasi. ID penulis saja
        # tidak cukup untuk membedakan artikel dan komentar. Join setara mendukung indeks articles.path.
        path = "rtrim(split_part(split_part(feedback_messages.reported_url, '?', 1), '#', 1), '/')"
        base_url = URL.url
        join = FeedbackMessage.sanitize_sql_array([<<~SQL.squish, { base_url: base_url }])
          INNER JOIN articles AS reported_articles ON reported_articles.path = CASE
            WHEN starts_with(#{path}, '/') THEN #{path}
            WHEN starts_with(#{path}, :base_url || '/') THEN substr(#{path}, length(:base_url) + 1)
          END
        SQL
        open_reports.where(reported_type: nil, reported_id: nil).joins(join)
          .where("feedback_messages.offender_id IS NULL OR feedback_messages.offender_id = reported_articles.user_id")
          .select("reported_articles.id AS article_id", "feedback_messages.created_at")
      end
    end
  end
end
