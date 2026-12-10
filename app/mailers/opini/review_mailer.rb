module Opini
  # Fork Opini Portal (F7b): email status tinjauan pra-terbit untuk penulis. Bersifat transaksional
  # (tidak mengikuti preferensi email notifikasi). Tidak pernah memuat `internal_note` atau nama peninjau.
  # Dikirim lewat `deliver_later` (ActiveJob = Sidekiq) oleh Opini::Review::Notifier.
  class ReviewMailer < ApplicationMailer
    %i[perlu_revisi dikembalikan_ke_draf ditolak disetujui trust_diberikan].each do |name|
      define_method(name) { prepare(name) }
    end

    helper Opini::ReviewHelper

    # Fork Opini Portal (UX5): job Sidekiq berjalan dengan I18n.locale bawaan (:en), sehingga subjek dan isi
    # surel keluar berbahasa Inggris. Pakai bahasa situs (Settings::UserExperience.default_locale), fallback :id.
    around_action :with_site_locale

    # Fork Opini Portal (F7): periksa kembali izin dan antrean saat job surel dijalankan.
    def ringkasan_harian
      @user = params[:user]
      return unless Opini::Review.enabled? && @user.email.present? && @user.confirmed? && Opini::Review.reviewer?(@user)

      pending = Opini::Review::Queue.pending(@user)
      @oldest = pending.includes(:article).order(:submitted_at, :id).limit(10).to_a
      return if @oldest.empty?

      @pending_count = pending.count
      @overdue_count = pending.where(submitted_at: ...Opini::Review::SLA.ago).count
      @reported_count = Opini::Review::Reported.count(@user)
      @queue_url = URL.url("/mod/tinjauan")
      @community = Settings::Community.community_name(subforem_id: @subforem_id)
      mail(to: @user.email, subject: t("opini.review.mailer.ringkasan_harian.subject", community: @community))
    end

    private

    def with_site_locale(&block)
      I18n.with_locale(site_locale, &block)
    end

    def site_locale
      configured = Settings::UserExperience.default_locale.to_s
      I18n.available_locales.map(&:to_s).include?(configured) ? configured.to_sym : :id
    end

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
      @review_mail_kind = name
      template = name == :dikembalikan_ke_draf ? :perlu_revisi : name
      mail(to: @user.email, template_name: template.to_s,
           subject: t("opini.review.mailer.#{name}.subject", title: @article.title, community: @community))
    end
  end
end
