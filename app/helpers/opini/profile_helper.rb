module Opini
  # Profil penulis (F4). Tanpa data per-pengguna (halaman di-cache di edge, vary X-Loggedin).
  module ProfileHelper
    ROLE_FIELDS = %w[employment_title work].freeze
    META_DESCRIPTION_LENGTH = 200

    # Tautan tab: /username, /username?filter=pilihan, ... (+ &page=N). Tab bawaan tanpa query.
    def opini_profile_path(user, tab: Opini::AuthorProfile::DEFAULT_TAB, page: nil)
      query = {}
      query[:filter] = tab unless tab == Opini::AuthorProfile::DEFAULT_TAB
      query[:page] = page if page.to_i > 1
      [user.path, query.to_query.presence].compact.join("?")
    end

    def opini_profile_bio(user)
      user.profile&.summary.presence
    end

    # Peran/jabatan singkat dari profile fields bawaan (hanya bila terisi).
    def opini_profile_role(profile)
      data = profile&.data
      return if data.blank?

      ROLE_FIELDS.filter_map { |field| data[field].to_s.strip.presence }.first
    end

    def opini_profile_location(profile)
      profile&.location.to_s.strip.presence
    end

    def opini_profile_joined(user)
      I18n.l(user.created_at.to_date, format: t("views.opini.profile.joined_format"))
    end

    def opini_profile_meta_description(user)
      bio = opini_profile_bio(user)
      return truncate(bio, length: META_DESCRIPTION_LENGTH, separator: " ") if bio

      t("views.opini.profile.meta.description", name: user.name, community: community_name)
    end

    # Hanya http(s) yang ditampilkan sebagai tautan (website_url divalidasi model, tetapi tetap disaring).
    def opini_profile_website(profile)
      url = profile&.website_url.to_s.strip
      url if url.match?(%r{\Ahttps?://}i)
    end

    def opini_profile_whatsapp_url(user)
      text = t("views.opini.profile.share.whatsapp_text", name: user.name, community: community_name,
                                                          url: user_url(user))
      "https://wa.me/?text=#{ERB::Util.url_encode(text)}"
    end

    def opini_profile_noindex?(user)
      user.score.negative? || user.spam_or_suspended?
    end
  end
end
