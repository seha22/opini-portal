module Opini
  # Fork Opini Portal (OD-20): banner slideshow di bawah navbar, semua halaman publik.
  # Data berasal dari Billboard placement_area "header_banner" (fitur bawaan Forem).
  #
  # Keterbatasan yang disengaja: respons daftar dibagi lewat cache edge untuk semua pengunjung
  # anonim, jadi hanya display_to (all / logged_in / logged_out) yang dihormati. Audience segment,
  # tag, geo, dan kuota tayang per pengguna TIDAK dipakai (lihat docs/HANDOFF.md, OD-20).
  module HeaderBanner
    AREA = "header_banner".freeze
    MAX_SLIDES = 8
    CACHE_KEY = "opini-header-banner-present-v1".freeze
    CACHE_TTL = 2.minutes

    # Cek murah yang sama untuk semua pengunjung (tanpa memandang login), dipakai layout untuk
    # memutuskan apakah placeholder dikeluarkan. Bila 0 billboard, layout tidak mengeluarkan apa pun.
    def self.any?
      return false if disabled?

      Rails.cache.fetch(CACHE_KEY, expires_in: CACHE_TTL) { live.exists? }
    end

    # Daftar slide untuk satu pengunjung. Urut deterministik: priority DESC, updated_at DESC, id DESC.
    def self.billboards(user_signed_in:)
      return [] if disabled?

      live.where(display_to: visible_display_to(user_signed_in))
        .order(priority: :desc, updated_at: :desc, id: :desc)
        .limit(MAX_SLIDES)
        .to_a
    end

    def self.live
      Billboard.approved_and_published.where(placement_area: AREA)
    end

    def self.visible_display_to(user_signed_in)
      user_signed_in ? %w[all logged_in] : %w[all logged_out]
    end

    def self.disabled?
      ApplicationConfig["DISABLE_BILLBOARDS"] == "yes"
    end

    private_class_method :live, :visible_display_to
  end
end
