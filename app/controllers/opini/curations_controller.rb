module Opini
  # Fork Opini Portal (F8): kurasi terlihat (Pilihan, Artikel Utama, Diangkat Kembali).
  # - Semua aksi 404 bila flag :opini_curation mati dan untuk selain staf (admin, super_admin, super moderator);
  #   tag moderator kanal tidak boleh karena slot bersifat situs.
  # - POST = pasang, DELETE = cabut; CSRF bawaan Rails. Respons `no-store`; view tidak memakai current_user.
  class CurationsController < ApplicationController
    before_action :no_store
    before_action :require_flag
    before_action :authenticate_user!
    before_action :require_staff
    before_action :load_article, only: %i[create destroy]

    def index
      @headlines = Opini::ArticleCuration.active_headlines.includes(:headline_by, article: :user)
        .limit(Opini::Curation::HEADLINE_SLOTS)
      @resurfaced = Opini::ArticleCuration.active_resurfaced.includes(:resurfaced_by, article: :user).limit(50)
      render :index, locals: { viewer: current_user }
    end

    def create
      apply(remove: false)
    end

    def destroy
      apply(remove: true)
    end

    private

    def apply(remove:)
      result = Opini::Curation.perform(params[:kind], remove, current_user, @article)
      flash[result.success? ? :opini_curation_notice : :opini_curation_error] = result.message
      redirect_to back_path
    end

    # Hanya dua tujuan tetap (tidak ada redirect terbuka): panel moderasi artikel atau halaman /mod/kurasi.
    def back_path
      return opini_curations_path if params[:back] == "index"

      "#{@article.path}/actions_panel"
    end

    def require_flag
      not_found unless Opini::Curation.enabled?
    end

    def require_staff
      not_found unless Opini::Curation.staff?(current_user)
    end

    def load_article
      @article = Article.find_by(id: params[:article_id])
      not_found unless @article
    end
  end
end
