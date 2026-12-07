module Opini
  # Fork Opini Portal (F7b): layar peninjau antrean tinjauan pra-terbit (/mod/tinjauan) + tarik ajuan penulis.
  #
  # - Semua aksi 404 bila flag :opini_review mati (tampilan/perilaku upstream utuh).
  # - Izin dihitung oleh Opini::Review (peran dibaca langsung dari DB): peninjau = staf atau moderator kanal
  #   resmi; per artikel `can_review?` (penulis/co-author tidak pernah boleh). Bukan peninjau => 404.
  # - Respons selalu `no-store`; view `opini/**` tidak boleh memakai helper per-pengguna, jadi pengguna dikirim
  #   sebagai local `viewer:`.
  class ReviewsController < ApplicationController
    REPORT_ACTIONS = %i[report mark_report return_to_draft].freeze
    FORM_ERRORS = %i[invalid_reasons note_too_short note_too_long].freeze

    before_action :no_store
    before_action :require_flag
    before_action :authenticate_user!
    before_action :require_reviewer, only: %i[index show approve revise reject] + REPORT_ACTIONS
    before_action :require_staff, only: %i[trust untrust]
    before_action :load_article, only: %i[show approve revise reject withdraw] + REPORT_ACTIONS
    before_action :require_article_reviewer, only: %i[show approve revise reject] + REPORT_ACTIONS
    before_action :require_digest, only: %i[approve revise reject]

    def index
      # Parameter `status` (tab), `tag` (kanal), dan `page` termasuk safe_params_list.vcl (Fastly).
      @tab = Opini::Review::Queue.tab(params[:status])
      @channel = params[:tag].presence
      @counts = Opini::Review::Queue.counts(current_user, channel: @channel)
      case @tab
      when Opini::Review::Queue::HISTORY_TAB
        @events = Opini::Review::Queue.history(current_user, channel: @channel)
      when Opini::Review::Reported::TAB
        @page = Opini::Review::Reported.page(current_user, channel: @channel, page: params[:page])
      else
        @page = Opini::Review::Queue.page(current_user, tab: @tab, channel: @channel, page: params[:page])
      end
      render :index, locals: { viewer: current_user }
    end

    def show
      render_show
    end

    def approve
      result = Opini::Review::Approve.call(current_user, @article, digest: params[:digest],
                                                                   feature: params[:feature] == "1")
      finish(result, :approved)
    end

    def revise
      decide(Opini::Review::RequestRevision, :revised)
    end

    def reject
      decide(Opini::Review::Reject, :rejected)
    end

    def report
      return not_found unless Opini::Review::Reported.pending?(@article)

      render :report, locals: { viewer: current_user }
    end

    def mark_report
      result = Opini::Review::Reported.mark_reviewed(current_user, @article)
      finish_report(result, :report_reviewed)
    end

    def return_to_draft
      result = Opini::Review::ReturnToDraft.call(
        current_user, @article,
        reason_codes: Array(params[:reason_codes]), note: params[:note],
        revoke_trust: params[:revoke_trust] == "1", reported_only: true
      )
      if FORM_ERRORS.include?(result.code) && Opini::Review::Reported.pending?(@article)
        @error = result.message
        return render :report, status: :unprocessable_entity, locals: { viewer: current_user }
      end

      finish_report(result, :returned_to_draft)
    end

    def withdraw
      return not_found unless @article.user_id == current_user.id

      result = Opini::Review::Withdraw.call(current_user, @article)
      respond_to do |format|
        format.json do
          if result.success?
            render json: { ok: true }
          else
            render json: { ok: false, error: result.message }, status: :unprocessable_entity
          end
        end
        format.any do
          flash[:global_notice] = t("opini.review.flash.withdrawn") if result.success?
          flash[:error] = result.message unless result.success?
          redirect_to "#{@article.path}/edit"
        end
      end
    end

    def trust
      user = User.find(params[:user_id])
      return not_found if Opini::Review.role_names(user).intersect?(Opini::Review::BLOCKED_ROLES)

      Opini::Review::Trust.grant!(user, actor: current_user, notify: true)
      flash[:global_notice] = t("opini.review.flash.trusted", name: user.username)
      redirect_back_to_queue
    end

    def untrust
      user = User.find(params[:user_id])
      Opini::Review::Trust.revoke!(user, actor: current_user)
      flash[:global_notice] = t("opini.review.flash.untrusted", name: user.username)
      redirect_back_to_queue
    end

    private

    def require_flag
      not_found unless Opini::Review.enabled?
    end

    def require_reviewer
      not_found unless Opini::Review.reviewer?(current_user)
    end

    def require_staff
      roles = Opini::Review.role_names(current_user)
      not_found unless roles.intersect?(Opini::Review::STAFF_ROLES) && !roles.intersect?(Opini::Review::BLOCKED_ROLES)
    end

    def load_article
      @article = Article.find_by(id: params[:id])
      not_found unless @article
    end

    def require_article_reviewer
      not_found unless Opini::Review.can_review?(current_user, @article)
    end

    def require_digest
      return if params[:digest].is_a?(String) && params[:digest].match?(/\A[0-9a-f]{64}\z/)

      finish(Opini::Review::Result.failure(:stale), nil)
    end

    def decide(service, notice)
      result = service.call(current_user, @article, reason_codes: Array(params[:reason_codes]),
                                                    note: params[:note], internal_note: params[:internal_note],
                                                    digest: params[:digest])
      return finish(result, notice) unless FORM_ERRORS.include?(result.code)

      @error = result.message
      render_show(status: :unprocessable_entity)
    end

    def finish(result, notice)
      if result.success?
        flash[:global_notice] = t("opini.review.flash.#{notice}", title: @article.title)
        redirect_to opini_reviews_path
      else
        flash[:error] = result.message
        redirect_to(result.code == :stale ? opini_review_path(@article.id) : opini_reviews_path)
      end
    end

    def finish_report(result, notice)
      if result.success?
        flash[:global_notice] = t("opini.review.flash.#{notice}", title: @article.title)
      else
        flash[:error] = result.message
      end
      redirect_to opini_reviews_path(status: Opini::Review::Reported::TAB)
    end

    # Tombol Percaya/Cabut ada di halaman detail (article_id) dan kembali ke sana bila dikirim.
    def redirect_back_to_queue
      article_id = params[:article_id].to_s
      redirect_to(article_id.match?(/\A\d+\z/) ? opini_review_path(article_id) : opini_reviews_path)
    end

    def render_show(status: :ok)
      @review = Opini::Review.review_for(@article)
      return not_found unless @review

      @events = Opini::ArticleReviewEvent.where(article_id: @article.id).chronological.includes(:actor)
      @edited = @review.content_digest.present? && @review.content_digest != Opini::Review.digest(@article)
      render :show, status: status, locals: { viewer: current_user }
    end
  end
end
