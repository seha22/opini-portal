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
          ReviewerNotifier.mark_read(article.id) # F7d: lonceng peninjau ditandai dibaca
          graduate(article.user)
        end
        result
      rescue Failed => e
        e.result
      rescue RateLimitChecker::LimitReached
        Result.failure(:rate_limited)
      ensure
        article.opini_review_bypass = nil
        article.opini_review_approved_schedule = nil
      end

      # Persetujuan sudah ter-commit; kegagalan graduasi tidak boleh membuatnya tampak gagal.
      def graduate(user)
        Trust.maybe_graduate!(user)
      rescue StandardError => e
        Rails.logger.error("[opini:review] graduasi gagal untuk user #{user&.id}: #{e.class}: #{e.message}")
      end

      def publish!(article, review)
        requested = review.requested_published_at
        now = Time.current
        published_at = requested&.future? ? requested : now.change(usec: now.usec)
        attributes = { published: true, published_at: published_at }
        article.opini_review_bypass = true
        if requested
          article.opini_review_approved_schedule = published_at
          markdown = sync_front_matter_schedule(article.body_markdown, published_at)
          attributes[:body_markdown] = markdown if markdown != article.body_markdown
        end
        updated = Articles::Updater.call(article.user, article, attributes)
        # Front matter `published: false` (penulis menyunting di editor v1 saat menunggu) menang atas parameter.
        return if updated.success && article.published

        errors = article.errors.full_messages.presence || [I18n.t("opini.review.errors.not_pending")]
        raise Failed, Result.failure(:publish_failed,
                                     I18n.t("opini.review.errors.publish_failed", errors: errors.to_sentence))
      end

      # Ganti nilai YAML saja agar editor v1 dan kolom tanggal tetap selaras setelah persetujuan.
      def sync_front_matter_schedule(markdown, published_at)
        markdown.sub(Articles::Unpublish::FRONT_MATTER) do |original|
          header, mapping = parse_schedule_header(original)
          next original unless mapping.is_a?(Psych::Nodes::Mapping)

          entry = mapping.children.each_slice(2).to_a.reverse_each.detect do |key, _value|
            key.is_a?(Psych::Nodes::Scalar) && key.value == "published_at"
          end
          next original unless entry

          value = entry.last
          next original if value.is_a?(Psych::Nodes::Scalar) &&
            Article.type_for_attribute("published_at").cast(value.value) == published_at

          lines = header.lines
          start_at = lines.first(value.start_line).sum(&:length) + value.start_column
          end_at = lines.first(value.end_line).sum(&:length) + value.end_column
          newline = "\n" if value.end_line > value.start_line && value.end_column.zero?
          header[start_at...end_at] = "#{published_at.iso8601(6).to_json}#{newline}"
          header
        end
      rescue Psych::SyntaxError
        markdown
      end

      def parse_schedule_header(header)
        [header, Psych.parse(header)&.root]
      rescue Psych::SyntaxError
        # Forem menerima front matter seperti judul berkolon setelah menormalkan sintaksnya.
        normalized = MarkdownProcessor::Fixer::FixAll.call(header)
        [normalized, Psych.parse(normalized)&.root]
      end
    end
  end
end
