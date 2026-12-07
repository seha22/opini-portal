module Opini
  module Review
    # Fork Opini Portal (F7b): notifikasi in-app + email untuk penulis atas peristiwa tinjauan
    # (docs/opini-f7-plan.md bag. 4.4). Berbasis event (`Opini::ArticleReviewEvent`, append-only), sehingga
    # Sidekiq worker cukup menerima id event dan tidak pernah memuat `internal_note` ke penulis.
    #
    # `enqueue` dipanggil dari service aksi; ia menunda sampai transaksi terluar commit dan tidak pernah
    # melempar galat (keputusan peninjau tidak boleh gagal karena notifikasi).
    module Notifier
      ACTION = "OpiniReview".freeze
      TRUST_ACTION = "OpiniReviewTrust".freeze
      ACTIONS = [ACTION, TRUST_ACTION].freeze
      EXCERPT = 200
      # kind event -> status yang ditampilkan
      STATUS = {
        "diajukan" => "menunggu_tinjauan", "diajukan_ulang" => "menunggu_tinjauan", "perlu_revisi" => "perlu_revisi",
        "dikembalikan_ke_draf" => "perlu_revisi", "ditolak" => "ditolak", "disetujui" => "disetujui",
        "trust_diberikan" => "trust_diberikan"
      }.freeze
      MAIL = {
        "perlu_revisi" => :perlu_revisi, "dikembalikan_ke_draf" => :dikembalikan_ke_draf, "ditolak" => :ditolak,
        "disetujui" => :disetujui, "trust_diberikan" => :trust_diberikan
      }.freeze
      REVIEW_EVENTS = (STATUS.keys - ["trust_diberikan"] + ["ditarik"]).freeze
      TRUST_EVENTS = %w[trust_diberikan trust_dicabut].freeze

      module_function

      def enqueue(event)
        return unless Opini::Review.enabled? && event&.persisted? && STATUS.key?(event.kind)

        ActiveRecord.after_all_transactions_commit do
          Opini::ReviewNotifyWorker.perform_async(event.id)
        rescue StandardError => e
          log_failure(event, e)
        end
      rescue StandardError => e
        log_failure(event, e)
      end

      # Dipanggil worker. Notifikasi in-app dulu (murah), lalu email (deliver_later).
      def deliver(event)
        status = STATUS[event.kind]
        return unless status && Opini::Review.enabled?

        Article.transaction do
          article = Article.lock.find_by(id: event.article_id)
          author = article&.user
          next unless author
          next if event.article_review_id && event.article_review&.author_id != author.id

          action = status == "trust_diberikan" ? TRUST_ACTION : ACTION
          next unless latest_event?(event, action)

          if create_notification(author, article, event, status, action)
            deliver_mail(author, event)
          end
        end
      end

      def latest_event?(event, action)
        kinds = action == TRUST_ACTION ? TRUST_EVENTS : REVIEW_EVENTS
        !Opini::ArticleReviewEvent.where(article_id: event.article_id, kind: kinds).exists?(id: (event.id + 1)..)
      end

      def create_notification(author, article, event, status, action)
        existing = Notification.where(user_id: author.id, notifiable: article, action: action)
        return if existing.pick(:json_data)&.fetch("event_id", nil) == event.id

        # Kunci artikel menyelaraskan penggantian notifikasi dengan keputusan dan worker lain.
        existing.delete_all
        Notification.create!(user_id: author.id, notifiable: article, action: action,
                             subforem_id: article.subforem_id, json_data: json_data(article, event, status))
      end

      def json_data(article, event, status)
        {
          event_id: event.id,
          status: status,
          reason_codes: Array(event.reason_codes),
          note_excerpt: event.note.to_s.truncate(EXCERPT, separator: " "),
          article: { id: article.id, title: article.title, path: article.path, edit_path: "#{article.path}/edit",
                     readable: article.published? && !article.scheduled? }
        }
      end

      def deliver_mail(author, event)
        method = MAIL[event.kind]
        return unless method && mailable?(author)

        Opini::ReviewMailer.with(event: event, user: author).public_send(method).deliver_later
      end

      def mailable?(user)
        user.email.present? && user.confirmed?
      end

      def log_failure(event, error)
        Rails.logger.error("[opini:review] notifikasi event #{event&.id} gagal: #{error.class}: #{error.message}")
      end
    end
  end
end
