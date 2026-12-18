module Opini
  # Fork Opini Portal (OD-20): daftar slide banner header (placement "header_banner").
  #
  # Turunan BillboardsController supaya memakai penentuan status login yang sama (tanpa memuat
  # Warden/`SELECT users.*`), filter before/after-action cache, dan guard cookie bersama. Hanya `show`
  # yang diganti, sehingga BillboardsController inti tidak diubah.
  #
  # Cache: pengunjung anonim mendapat respons yang dibagi lewat edge (display_to = all / logged_out).
  # Pengguna login TIDAK dibagi (tanpa header cache publik), karena daftar bergantung status login.
  class HeaderBannersController < ::BillboardsController
    def show
      skip_authorization
      RequestStore.store[:user_signed_in] = viewer_signed_in?
      request.session_options[:skip] = true unless remembered_user_restored?

      if Opini::HeaderBanner.disabled?
        set_cache_control_headers(180) unless viewer_signed_in?
        render plain: ""
        return
      end

      if edge_cached_response?
        set_cache_control_headers(BillboardPlacementAreaConfig.cache_expiry_seconds_for(Opini::HeaderBanner::AREA))
        request.session_options[:skip] = true unless remembered_user_restored? || flash_pending?
      end

      @billboards = Opini::HeaderBanner.billboards(user_signed_in: viewer_signed_in?)
      set_surrogate_key_header(*surrogate_keys) if edge_cached_response?

      render partial: "opini/header_banner", locals: { billboards: @billboards }, layout: false
    end

    private

    def surrogate_keys
      [
        *@billboards.map(&:record_key),
        BillboardPlacementAreaConfig::RESPONSES_SURROGATE_KEY,
        BillboardPlacementAreaConfig.responses_surrogate_key_for(Opini::HeaderBanner::AREA),
      ].compact
    end
  end
end
