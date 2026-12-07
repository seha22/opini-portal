module Opini
  # Fork Opini Portal (F7a): satu baris tinjauan aktif per artikel (antrean pra-terbit).
  # Status tampil diturunkan di Opini::Review.status_for; aksi lewat service Opini::Review::*.
  class ArticleReview < ApplicationRecord
    self.table_name = "article_reviews"

    STATES = %w[menunggu_tinjauan perlu_revisi ditolak disetujui].freeze

    belongs_to :article
    belongs_to :author, class_name: "User"
    belongs_to :reviewer, class_name: "User", optional: true
    has_many :events, class_name: "Opini::ArticleReviewEvent", inverse_of: :article_review, dependent: nil

    validates :state, inclusion: { in: STATES }
    validates :round, numericality: { only_integer: true, greater_than: 0 }
    validates :submitted_at, presence: true
    validates :article_id, uniqueness: true

    scope :pending, -> { where(state: "menunggu_tinjauan") }
    scope :for_channels, ->(slugs) { where(channel: slugs) }

    STATES.each do |name|
      define_method(:"#{name}?") { state == name }
    end
  end
end
