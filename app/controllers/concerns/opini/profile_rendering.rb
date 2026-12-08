module Opini
  # Satu titik cabang profil penulis editorial untuk StoriesController#handle_user_index.
  # Dipakai bersama Opini::HomeRendering (opini_html_format?). View TIDAK boleh memakai
  # current_user / session_current_user_id: halaman di-cache di edge (vary X-Loggedin).
  module ProfileRendering
    extend ActiveSupport::Concern

    private

    # `?view=comments` (daftar komentar) tetap memakai tampilan bawaan.
    def opini_profile?
      Opini::AuthorProfile.enabled? && opini_html_format? && params[:view].blank?
    end

    def render_opini_profile
      @opini_profile = true
      @opini_tab = Opini::AuthorProfile.normalize_tab(params[:filter])
      @opini_page = Opini::AuthorProfile.normalize_page(page_number_param)
      @opini_page = 1 unless Opini::AuthorProfile::LIST_TABS.include?(@opini_tab)

      set_surrogate_key_header(*@user.profile_cache_keys, Opini::WriterBadge::SURROGATE_KEY) # Fork Opini Portal (F11)

      # TTL pendek: tab Pilihan bergantung pada status featured artikel yang tidak membersihkan kunci profil.
      set_cache_control_headers(60, stale_while_revalidate: 60, stale_if_error: 86_400)

      render template: "opini/profile/show"
    end
  end
end
