module Opini
  module Review
    # Fork Opini Portal (F7b): bagian `review` pada payload editor (`data-opini-editor`) untuk PENULIS.
    # Sengaja tidak memuat `internal_note`, `actor`, atau identitas peninjau: aksi peninjau tampil sebagai
    # "Tim kurasi" (`by: "team"`). nil bila flag :opini_review mati (editor tampil seperti F4).
    module AuthorPayload
      HISTORY_KINDS = %w[diajukan diajukan_ulang ditarik perlu_revisi ditolak disetujui dikembalikan_ke_draf].freeze
      FEEDBACK_KINDS = %w[perlu_revisi ditolak dikembalikan_ke_draf].freeze
      TEAM_KINDS = %w[perlu_revisi ditolak disetujui dikembalikan_ke_draf].freeze
      GUIDELINES_PATH = "/code-of-conduct".freeze

      module_function

      def call(article)
        return unless Opini::Review.enabled?

        review = Opini::Review.review_for(article)
        status = Opini::Review.status_for(article, review: review)
        history = events(article).map { |event| entry(event) }
        required = article.user ? !Opini::Review.exempt?(article.user, article) : false
        payload = {
          required: required,
          status: status.to_s,
          round: review&.round,
          submitted_at: review&.submitted_at&.iso8601,
          latest: latest(status, history),
          history: history,
          withdraw_url: (withdraw_path(article) if status == :menunggu_tinjauan),
          guidelines_url: GUIDELINES_PATH,
          labels: I18n.t("opini.review.editor")
        }
        if required && article.published_at&.past? && status.in?(%i[menunggu_tinjauan perlu_revisi])
          requested_at = review.requested_published_at
          payload[:editor_published_at] = (requested_at if requested_at&.future?)
        end
        payload
      end

      def events(article)
        return [] unless article.persisted?

        Opini::ArticleReviewEvent.where(article_id: article.id, kind: HISTORY_KINDS).chronological
      end

      def entry(event)
        {
          kind: event.kind,
          kind_label: I18n.t("opini.review.events.#{event.kind}"),
          by: TEAM_KINDS.include?(event.kind) ? "team" : "author",
          round: event.round,
          at: event.created_at.iso8601,
          reasons: Array(event.reason_codes).map { |code| { code: code, label: Reasons.label(code) } },
          note: event.note.presence
        }
      end

      # Setelah penarikan ajuan ulang, tetap tampilkan permintaan revisi yang perlu ditindaklanjuti.
      def latest(status, history)
        return history.last unless %i[perlu_revisi ditolak].include?(status)

        history.reverse_each.detect { |item| FEEDBACK_KINDS.include?(item[:kind]) }
      end

      def withdraw_path(article)
        Rails.application.routes.url_helpers.opini_review_withdraw_path(article.id)
      end
    end
  end
end
