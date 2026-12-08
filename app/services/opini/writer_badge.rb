module Opini
  # Fork Opini Portal (F11): lencana "Penulis Terpercaya" TANPA unggah identitas, memakai Badge/BadgeAchievement
  # bawaan Forem. Pemberian manual oleh admin (Admin > Badges atau rake); rake `candidates` hanya menampilkan.
  # Lencana = sinyal publik; peran F7 `opini_trusted_writer` (lewati antrean tinjauan) TIDAK diubah olehnya.
  # Flag :opini_badges (mati secara bawaan) hanya mengatur TAMPILAN lencana di tema Opini; data tetap ada.
  module WriterBadge
    FLAG = :opini_badges
    SLUG = "penulis-terpercaya".freeze
    TITLE = "Penulis Terpercaya".freeze
    PAGE_PATH = "/lencana-penulis-terpercaya".freeze
    SURROGATE_KEY = "opini-writer-badges".freeze

    # Kriteria minimum publik (situs baru). Admin tetap menilai kualitas.
    MIN_ACCOUNT_AGE = 60.days
    MIN_PUBLISHED = 5
    MIN_FEATURED = 2
    BLOCKING_ROLES = %w[suspended spam comment_suspended].freeze
    VERSION_KEY = "opini-badge-version".freeze
    HOLDERS_TTL = 10.minutes
    IMAGE_PATH = "app/assets/images/opini/penulis-terpercaya.png".freeze
    SOCIAL_HANDLES = %i[github_username twitter_username].freeze

    Result = Struct.new(:success, :code, :message, keyword_init: true) do
      def success?
        success
      end

      def self.ok(code, **opts)
        new(success: true, code: code, message: I18n.t("opini.badges.results.#{code}", **opts))
      end

      def self.failure(code, **opts)
        new(success: false, code: code, message: I18n.t("opini.badges.errors.#{code}", **opts))
      end
    end

    module_function

    def enabled?
      FeatureFlag.enabled?(FLAG)
    end

    def badge
      Badge.find_by(slug: SLUG)
    end

    # Token kunci fragment cache; kosong bila flag mati (kunci lama tetap persis sama).
    def cache_token
      return "" unless enabled?

      "w#{RequestStore.fetch(:opini_badge_version) { Rails.cache.read(VERSION_KEY) || '0' }}"
    end

    def holder?(user_id)
      return false unless user_id

      token = cache_token
      return false if token.empty?

      holders = RequestStore.fetch(:opini_badge_holders) do
        Rails.cache.fetch("opini-badge-holders-#{token}", expires_in: HOLDERS_TTL) do
          achievements.distinct.pluck(:user_id)
        end.to_set
      end
      holders.include?(user_id)
    end

    # Fragmen dan kumpulan ID memakai versi yang sama. Request lama hanya bisa mengisi cache versi lama.
    def refresh_caches!
      Rails.cache.write(VERSION_KEY, SecureRandom.hex(8))
      RequestStore.store.delete(:opini_badge_version)
      RequestStore.store.delete(:opini_badge_holders)
      return if Rails.env.development?

      EdgeCache::PurgeByKeyWorker.perform_async([SURROGATE_KEY], ["/"])
    end

    # Idempoten; membuat Badge bila belum ada. Tidak menimpa Badge yang sudah ada (admin bisa menyuntingnya).
    def setup!
      existing = badge
      return [existing, false] if existing

      created = Tempfile.create(["penulis-terpercaya", ".png"], binmode: true) do |file|
        IO.copy_stream(Rails.root.join(IMAGE_PATH), file)
        file.rewind
        Badge.create!(title: TITLE, slug: SLUG, description: I18n.t("opini.badges.description", locale: :id),
                      badge_image: file, allow_multiple_awards: false)
      end
      [created, true]
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
      existing = badge
      raise unless existing

      [existing, false]
    end

    # Pengguna yang memenuhi kriteria dan belum memegang lencana. Hanya menampilkan; tidak memberi.
    def candidates
      # F8 menghitung Artikel Utama hanya selama masih featured, jadi setiap tulisan masuk paling banyak sekali.
      active_authors = Article.published.full_posts.group(:user_id).having("COUNT(*) >= ?", MIN_PUBLISHED)
        .having("COUNT(*) FILTER (WHERE featured) >= ?", MIN_FEATURED).select(:user_id)
      profile_fields = Profile.attributes
      User.where(created_at: ..MIN_ACCOUNT_AGE.ago, id: active_authors)
        .where.not(id: achievements.select(:user_id)).includes(:profile, :roles).find_each.select do |user|
        user.roles.none? { |role| BLOCKING_ROLES.include?(role.name) } && complete_profile?(user, profile_fields)
      end
    end

    def award!(user, rewarder: nil)
      return Result.failure(:no_user) unless user
      return Result.failure(:no_badge) unless (record = badge)

      awarded = user.with_lock do
        next if record.badge_achievements.exists?(user_id: user.id)

        message = I18n.t("opini.badges.reward_message", locale: :id, community: Settings::Community.community_name)
        record.badge_achievements.create!(
          user: user, rewarder: rewarder, rewarding_context_message_markdown: message,
        )
      end
      return Result.failure(:already_awarded, username: user.username) unless awarded

      Rails.logger.info("[opini:badges] award user=#{user.id} by=#{rewarder&.id || 'rake'}")
      Result.ok(:awarded, username: user.username)
    end

    def revoke!(user, reason: nil)
      return Result.failure(:no_user) unless user
      return Result.failure(:no_badge) unless (record = badge)

      revoked = user.with_lock do
        awards = record.badge_achievements.where(user_id: user.id).to_a
        awards.each(&:destroy!)
        awards.any?
      end
      return Result.failure(:not_awarded, username: user.username) unless revoked

      detail = reason.to_s.squish.truncate(300).presence || "Tidak dicantumkan"
      Rails.logger.info("[opini:badges] revoke user=#{user.id} reason=#{detail.inspect}")
      Result.ok(:revoked, username: user.username)
    end

    def achievements
      BadgeAchievement.where(badge_id: Badge.where(slug: SLUG).select(:id))
    end
    private_class_method :achievements

    def complete_profile?(user, profile_fields)
      profile = user.profile
      return false if user.name.blank? || user[:profile_image].blank? || profile&.summary.blank?

      profile.website_url.present? || SOCIAL_HANDLES.any? { |attribute| user.public_send(attribute).present? } ||
        profile_fields.any? { |field| http_link?(profile.data&.[](field)) }
    end
    private_class_method :complete_profile?

    def http_link?(value)
      uri = URI.parse(value.to_s.strip)
      uri.is_a?(URI::HTTP) && uri.host.present?
    rescue URI::InvalidURIError
      false
    end
    private_class_method :http_link?

    def flag_line
      state = if enabled?
                "nyala"
              else
                FeatureFlag.exist?(FLAG) ? "mati" : "mati (belum dibuat)"
              end
      "flag #{FLAG}: #{state}"
    end

    def status_lines
      record = badge
      badge_status = if record
                       "ada (pemegang: #{record.badge_achievements.distinct.count(:user_id)})"
                     else
                       "belum dibuat (jalankan opini:badges:setup)"
                     end
      [flag_line, "lencana #{SLUG}: #{badge_status}"]
    end
  end
end
