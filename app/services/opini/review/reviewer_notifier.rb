module Opini
  module Review
    # Fork Opini Portal (F7d): notifikasi lonceng (in-app) ke PENINJAU untuk setiap pengajuan baru
    # (event `diajukan` / `diajukan_ulang`). Tanpa email langsung; ringkasan harian 08.00 WIB tidak berubah.
    #
    # - Penerima mengikuti aturan peninjau F7 (`Opini::Review.can_review?`): admin, super_admin,
    #   super moderator, dan tag moderator kanal resmi artikel; penulis/co-author dan akun diblokir
    #   dikecualikan. Dihitung massal (satu kueri peran) agar tidak N+1; peran dibaca langsung dari DB.
    # - Satu baris per (peninjau, artikel, action) sesuai unique index `notifications`. Pengajuan ulang
    #   memperbarui baris itu (unread, event_id baru, notified_at naik); `event_id` mendeteksi retry
    #   (sama) dan event lama yang terlambat (jangan menimpa yang lebih baru).
    # - Notifikasi penulis (action "OpiniReview", Notifier) tidak tersentuh.
    module ReviewerNotifier
      ACTION = "OpiniReviewQueue".freeze
      EVENTS = %w[diajukan diajukan_ulang].freeze

      module_function

      # Dipanggil dari service aksi; menunda sampai transaksi terluar commit dan tidak pernah melempar.
      def enqueue(event)
        return unless Opini::Review.enabled? && event&.persisted? && EVENTS.include?(event.kind)

        ActiveRecord.after_all_transactions_commit do
          Opini::ReviewReviewerNotifyWorker.perform_async(event.id)
        rescue StandardError => e
          log_failure(event, e)
        end
      rescue StandardError => e
        log_failure(event, e)
      end

      # Dipanggil worker (idempoten).
      def deliver(event)
        return unless event && EVENTS.include?(event.kind) && Opini::Review.enabled?

        Article.transaction do
          article = Article.lock.find_by(id: event.article_id)
          next unless article && current_submission?(event, article)

          upsert_all(article, event, recipient_ids(article))
        end
      end

      # Tandai notifikasi peninjau sudah dibaca setelah keputusan akhir (disetujui/ditolak/dll).
      def mark_read(article_id)
        Notification.where(notifiable_type: "Article", notifiable_id: article_id, action: ACTION, read: false)
          .update_all(read: true, read_at: Time.current, updated_at: Time.current)
      rescue StandardError => e
        Rails.logger.error("[opini:review] tandai dibaca artikel #{article_id} gagal: #{e.class}: #{e.message}")
      end

      # Hanya pengajuan terbaru dan artikel yang memang masih menunggu tinjauan.
      def current_submission?(event, article)
        return false unless Opini::ArticleReview.exists?(article_id: article.id, state: "menunggu_tinjauan")

        !Opini::ArticleReviewEvent.where(article_id: article.id, kind: EVENTS).exists?(id: (event.id + 1)..)
      end

      def recipient_ids(article)
        excluded = [article.user_id, *Array(article.co_author_ids)].compact
        candidate_ids = candidate_user_ids(article) - excluded
        return [] if candidate_ids.empty?

        blocked = User.joins(:roles)
          .where(id: candidate_ids, roles: { name: Opini::Review::BLOCKED_ROLES }).distinct.ids
        candidate_ids - blocked
      end

      # Staf + tag moderator kanal resmi artikel (atau tag moderator tanpa batas tag).
      def candidate_user_ids(article)
        tag_ids = Tag.where(name: Opini::ChannelModeration.channels_for(article)).ids
        staff = Role.where(name: Opini::Review::STAFF_ROLES)
        # Artikel tanpa kanal resmi: hanya staf (sama dengan `can_review?`).
        return User.joins(:roles).merge(staff).distinct.ids if tag_ids.empty?

        moderators = Role.where(name: "tag_moderator", resource_type: "Tag", resource_id: [*tag_ids, nil])
        User.joins(:roles).merge(staff.or(moderators)).distinct.ids
      end

      def upsert_all(article, event, user_ids)
        return if user_ids.empty?

        existing = Notification.where(user_id: user_ids, notifiable: article, action: ACTION).index_by(&:user_id)
        data = json_data(article, event)
        user_ids.each do |user_id|
          row = existing[user_id]
          if row
            refresh(row, event, data)
          else
            create_row(user_id, article, data)
          end
        end
      end

      def refresh(row, event, data)
        return if row.json_data&.fetch("event_id", 0).to_i >= event.id

        row.update!(json_data: data, read: false, read_at: nil, notified_at: Time.current)
      end

      def create_row(user_id, article, data)
        # Savepoint: galat unik tidak membatalkan transaksi luar; artikel terkunci sehingga jarang terjadi.
        Notification.transaction(requires_new: true) do
          Notification.create!(user_id: user_id, notifiable: article, action: ACTION,
                               subforem_id: article.subforem_id, json_data: data)
        end
      rescue ActiveRecord::RecordNotUnique
        nil # worker lain sudah membuatnya
      end

      def json_data(article, event)
        submitter = article.user
        {
          event_id: event.id,
          kind: event.kind,
          round: event.round,
          submitter: { id: submitter.id, name: submitter.name, path: submitter.path },
          article: { id: article.id, title: article.title },
          review_path: Rails.application.routes.url_helpers.opini_review_path(article.id),
          queue_path: Rails.application.routes.url_helpers.opini_reviews_path
        }
      end

      def log_failure(event, error)
        Rails.logger.error("[opini:review] lonceng peninjau event #{event&.id} gagal: #{error.class}: #{error.message}")
      end
    end
  end
end
