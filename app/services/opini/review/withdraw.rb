module Opini
  module Review
    # Fork Opini Portal (F7a): penulis menarik ajuan yang masih menunggu.
    #
    # - Ajuan pertama yang belum pernah diputuskan: baris review dihapus (artikel kembali jadi draf biasa);
    #   event `ditarik` tetap tersimpan lewat article_id.
    # - Artikel yang sudah pernah diputuskan peninjau (Perlu Revisi / dikembalikan ke draf): review kembali ke
    #   `perlu_revisi` (putaran dipertahankan). Menghapus barisnya akan membuka jalan terbit tanpa tinjauan
    #   untuk artikel yang pernah tayang lalu dikembalikan (temuan review F7a).
    module Withdraw
      DECIDED_KINDS = %w[perlu_revisi dikembalikan_ke_draf].freeze

      module_function

      # @return [Opini::Review::Result]
      def call(author, article)
        return Result.failure(:not_author) unless author && article.user_id == author.id

        result = ApplicationRecord.transaction do
          Article.lock.find(article.id) # urutan kunci: artikel lalu review (sama dengan jalur simpan artikel)
          review = Opini::ArticleReview.lock.find_by(article_id: article.id)
          next Result.failure(:not_pending) unless review&.menunggu_tinjauan?

          if decided_before?(review)
            review.update!(state: "perlu_revisi")
            kept = review
          else
            review.destroy!
            kept = nil
          end
          Opini::ArticleReviewEvent.create!(article_review: kept, article_id: article.id, actor: author,
                                            kind: "ditarik", round: review.round)
          Result.ok(kept)
        end
        ReviewerNotifier.mark_read(article.id) if result.success? # F7d: item keluar dari antrean
        result
      end

      def decided_before?(review)
        review.round > 1 ||
          Opini::ArticleReviewEvent.exists?(article_id: review.article_id, kind: DECIDED_KINDS)
      end
    end
  end
end
