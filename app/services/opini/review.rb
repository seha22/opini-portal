module Opini
  # Fork Opini Portal (F7a): antrean tinjauan pra-terbit dan Perlu Revisi (docs/opini-f7-plan.md).
  # Flag :opini_review (mati secara bawaan) + ENV OPINI_REVIEW_ENABLED=false sebagai sakelar darurat.
  # Flag mati = alur terbit upstream 100%.
  #
  # Peran selalu dibaca langsung dari DB (bukan cache peran Forem) agar pemberian/pencabutan
  # berlaku seketika.
  module Review
    FLAG = :opini_review
    ENV_SWITCH = "OPINI_REVIEW_ENABLED".freeze
    TRUST_ROLE = :opini_trusted_writer
    GRADUATION_COUNT = 3
    REJECTION_WINDOW = 90.days
    # Penulis lulus yang punya penolakan dalam jendela ini tetap masuk antrean (rencana bag. 3.1).
    REJECTION_HOLD = 30.days
    MIN_ACCOUNT_AGE = 24.hours
    SLA = 48.hours
    MIN_NOTE = 20

    STAFF_ROLES = %w[admin super_admin super_moderator].freeze
    EXEMPT_ROLES = (STAFF_ROLES + %w[trusted tag_moderator]).freeze
    HOLD_ROLES = %w[limited warned].freeze
    BLOCKED_ROLES = %w[spam suspended].freeze
    OPEN_STATES = %w[menunggu_tinjauan perlu_revisi ditolak].freeze

    # Hasil service aksi. `code` = simbol galat (kunci i18n opini.review.errors.*), nil bila sukses.
    Result = Struct.new(:success, :code, :message, :review, keyword_init: true) do
      def success?
        success
      end

      def self.ok(review = nil)
        new(success: true, review: review)
      end

      def self.failure(code, message = nil)
        new(success: false, code: code, message: message || I18n.t("opini.review.errors.#{code}"))
      end
    end

    module_function

    def enabled?
      FeatureFlag.enabled?(FLAG) && ENV[ENV_SWITCH] != "false"
    end

    # Nama peran user, langsung dari DB.
    def role_names(user)
      return [] unless user&.id

      Role.joins("INNER JOIN users_roles ON users_roles.role_id = roles.id")
        .where(users_roles: { user_id: user.id }).distinct.pluck(:name)
    end

    # true = artikel boleh terbit tanpa antrean (rencana bag. 3.1).
    def exempt?(user, article)
      return true unless article.full_post?
      return false unless user

      roles = role_names(user)
      return true if roles.intersect?(EXEMPT_ROLES)

      review = review_for(article)
      # Artikel yang sedang dibuka tinjauannya (mis. dikembalikan ke draf) selalu ditinjau ulang.
      return false if review && OPEN_STATES.include?(review.state)
      return true if review&.disetujui? || published_before?(article)

      trusted_writer?(user, roles)
    end

    def trusted_writer?(user, roles = role_names(user))
      return false unless roles.include?(TRUST_ROLE.to_s)
      return false if roles.intersect?(HOLD_ROLES + BLOCKED_ROLES)

      !recently_rejected?(user, REJECTION_HOLD)
    end

    def recently_rejected?(user, window)
      Opini::ArticleReview.where(author_id: user.id, state: "ditolak").exists?(reviewed_at: window.ago..)
    end

    # Pernah tayang sebelum perubahan ini (nilai di database, bukan nilai yang sedang di-assign).
    def published_before?(article)
      return false unless article.persisted?

      published_at = article.published_at_in_database
      return false if published_at.blank? || published_at.future?

      article.published_in_database || article.nth_published_by_author_in_database.to_i.positive?
    end

    # Jadwal baru berlaku untuk draf pascaterbit dalam antrean, bukan edit artikel yang masih tayang.
    def reschedule_returned_draft?(article, requested_at)
      return false if article.published_in_database || requested_at.nil? || !enabled?
      return requested_at == article.opini_review_approved_schedule if article.opini_review_bypass
      return false unless requested_at.future?
      return false if role_names(article.user).intersect?(EXEMPT_ROLES)

      review_for(article)&.state.in?(%w[menunggu_tinjauan perlu_revisi])
    end

    # Admin/super admin/super moderator atau moderator kanal resmi mana pun.
    def reviewer?(user)
      return false unless user
      return false if role_names(user).intersect?(BLOCKED_ROLES)
      return true if staff?(user)

      Opini::Channels.slugs.intersect?(user.moderator_for_tags_not_cached)
    end

    def staff?(user)
      role_names(user).intersect?(STAFF_ROLES)
    end

    def can_review?(user, article)
      return false unless user && article.is_a?(Article) && article.persisted?
      return false if article.user_id == user.id || Array(article.co_author_ids).include?(user.id)

      roles = role_names(user)
      return false if roles.intersect?(BLOCKED_ROLES)
      return true if roles.intersect?(STAFF_ROLES)

      Opini::Moderation.channel_moderator?(article, user)
    end

    # :draf / :menunggu_tinjauan / :perlu_revisi / :ditolak / :terbit / :terjadwal
    # `review:` memungkinkan pemanggil yang sudah memuat (preload) baris review menghindari kueri per artikel.
    def status_for(article, review: :query)
      if article.published?
        return article.scheduled? ? :terjadwal : :terbit
      end

      review = review_for(article) if review == :query
      return review.state.to_sym if review && OPEN_STATES.include?(review.state)

      :draf
    end

    # Sidik versi tulisan yang dibaca peninjau: judul, isi, cover, lead, dan tag (urut stabil).
    # Perubahan salah satunya setelah halaman dibuka membuat aksi peninjau ditolak (:stale).
    def digest(article)
      tags = article.cached_tag_list.to_s.split(",").map(&:strip).compact_blank.sort.join(",")
      parts = [article.title, article.body_markdown, article.main_image, article.description, tags]
      if Opini::ArticleKinds.enabled? && article.opini_kind.present? # Fork Opini Portal (F12)
        parts.concat(article.values_at(*Opini::ArticleKinds::FIELDS))
      end
      Digest::SHA256.hexdigest(parts.map(&:to_s).join("\u0000"))
    end

    def channel_for(article)
      Opini::Channels.channel_for(article)
    end

    def review_for(article)
      return unless article.persisted?

      Opini::ArticleReview.find_by(article_id: article.id)
    end
  end
end
