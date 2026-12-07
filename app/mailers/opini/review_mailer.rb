module Opini
  # Fork Opini Portal (F7b): email status tinjauan pra-terbit untuk penulis. Bersifat transaksional
  # (tidak mengikuti preferensi email notifikasi). Tidak pernah memuat `internal_note` atau nama peninjau.
  # Dikirim lewat `deliver_later` (ActiveJob = Sidekiq) oleh Opini::Review::Notifier.
  class ReviewMailer < ApplicationMailer
    %i[perlu_revisi ditolak disetujui trust_diberikan].each do |name|
      define_method(name) { prepare(name) }
    end

    private

    def prepare(name)
      @event = params[:event]
      @user = params[:user] || @event.article.user
      @article = @event.article
      return unless Opini::Review.enabled? && @user.id == @article.user_id && @user.email.present? && @user.confirmed?

      @community = Settings::Community.community_name(subforem_id: @subforem_id)
      @reasons = Array(@event.reason_codes).map { |code| Opini::Review::Reasons.label(code) }
      @note = @event.note.to_s
      @edit_url = URL.url("#{@article.path}/edit")
      @article_url = URL.url(@article.path)
      @readable = @article.published? && !@article.scheduled?
      @guidelines_url = URL.url("/code-of-conduct")
      mail(to: @user.email, subject: t("opini.review.mailer.#{name}.subject", title: @article.title,
                                                                              community: @community))
    end
  end
end
