module Opini
  # Satu titik cabang beranda editorial untuk StoriesController#handle_base_index.
  # View TIDAK boleh memakai current_user / session_current_user_id: halaman ini
  # di-cache di edge (vary hanya X-Loggedin) dan identik untuk semua pengguna.
  module HomeRendering
    extend ActiveSupport::Concern

    private

    # Hanya URL beranda polos; /latest, /top/*, /curated, /discover, /following, /t/* tetap bawaan.
    def opini_home?
      Opini::Home.enabled? && opini_html_format? && !agent_page_request? &&
        params[:timeframe].blank? && params[:feed_type].blank? && params[:tag].blank?
    end

    # `Accept: */*` (curl, banyak crawler) dinegosiasikan Rails menjadi Mime::ALL, bukan HTML;
    # perlakukan sama seperti HTML. JSON, XML, dsb. tetap memakai jalur bawaan.
    def opini_html_format?
      format = request.format
      format.nil? || format.html? || format == Mime::ALL
    end

    def render_opini_home
      @opini_home = true
      @opini_filter = Opini::Home.normalize_filter(params[:filter])
      @opini_page = Opini::Home.normalize_page(page_number_param)

      # Fork Opini Portal (F11): kartu beranda ikut dibersihkan ketika lencana berubah.
      set_surrogate_key_header "main_app_home_page", "opini-home", Opini::WriterBadge::SURROGATE_KEY
      set_cache_control_headers(60, stale_while_revalidate: 60, stale_if_error: 86_400)

      render template: "opini/home/index"
    end
  end
end
