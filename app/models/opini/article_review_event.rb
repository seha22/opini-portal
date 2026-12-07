module Opini
  # Fork Opini Portal (F7a): riwayat tinjauan, append-only. `note` untuk penulis; `internal_note` hanya
  # untuk peninjau (jangan pernah dikirim ke penulis/publik/API).
  class ArticleReviewEvent < ApplicationRecord
    self.table_name = "article_review_events"

    KINDS = %w[diajukan diajukan_ulang ditarik perlu_revisi ditolak disetujui dikembalikan_ke_draf
               trust_diberikan trust_dicabut laporan_ditinjau].freeze
    MAX_NOTE = 2000

    belongs_to :article_review, class_name: "Opini::ArticleReview", optional: true, inverse_of: :events
    belongs_to :article
    belongs_to :actor, class_name: "User", optional: true

    validates :kind, inclusion: { in: KINDS }
    validates :note, :internal_note, length: { maximum: MAX_NOTE }
    validate :known_reason_codes

    scope :chronological, -> { order(:created_at, :id) }

    def readonly?
      persisted? || super
    end

    private

    def known_reason_codes
      unknown = Array(reason_codes) - Opini::Review::Reasons::CODES
      return if unknown.empty?

      errors.add(:reason_codes, :inclusion)
    end
  end
end
