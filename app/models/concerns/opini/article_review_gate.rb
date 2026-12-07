module Opini
  # Fork Opini Portal (F7a): gerbang antrean tinjauan pra-terbit pada Article (docs/opini-f7-plan.md bag. 2.2).
  #
  # `opini_review_gate` didaftarkan di app/models/article.rb SETELAH
  # `before_validation :evaluate_markdown, :create_slug, :set_published_date`, sehingga `published` dari
  # front matter (editor v1/API), Feeds, Automations, dan Creator/Updater semuanya tertangkap.
  # Bila penulis belum boleh terbit langsung, artikel disimpan sebagai draf (published=false,
  # published_at kembali ke nilai DB) dan baris review dibuat/diperbarui di after_save (transaksi
  # yang sama dengan penyimpanan artikel, jadi ikut batal bila penyimpanan gagal).
  module ArticleReviewGate
    extend ActiveSupport::Concern

    included do
      # Baris dihapus oleh FK `on_delete: :cascade` saat artikel dihapus.
      has_one :opini_review, class_name: "Opini::ArticleReview", inverse_of: :article, dependent: nil
      has_many :opini_review_events, class_name: "Opini::ArticleReviewEvent", inverse_of: :article, dependent: nil

      # Dipasang Opini::Review::Approve agar persetujuan memakai jalur Updater bawaan apa adanya.
      attr_accessor :opini_review_bypass, :opini_review_approved_schedule

      after_save :opini_review_record_submission, if: :opini_review_staged?
    end

    def opini_review_staged?
      @opini_review_staged == true
    end

    private

    def opini_review_gate
      @opini_review_staged = false
      return unless published && will_save_change_to_published?
      return if opini_review_bypass
      return unless Opini::Review.enabled?
      return if Opini::Review.exempt?(user, self)

      if Opini::Review.review_for(self)&.ditolak?
        # errors.clear terjadi sebelum callback validasi, jadi galat ini membuat record invalid (save → false).
        errors.add(:base, I18n.t("opini.review.errors.rejected"))
        return
      end

      opini_review_stage
    end

    def opini_review_stage
      @opini_review_requested_published_at = published_at if published_at&.future?
      self.published = false
      self.published_at = published_at_in_database
      @opini_review_staged = true
    end

    def opini_review_record_submission
      @opini_review_staged = false
      Opini::Review::Submit.record!(self, requested_published_at: @opini_review_requested_published_at)
    end
  end
end
