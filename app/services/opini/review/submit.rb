module Opini
  module Review
    # Fork Opini Portal (F7a): mencatat pengajuan dari gerbang Article (after_save, dalam transaksi simpan).
    #
    # - Belum ada review / sebelumnya disetujui (dikembalikan lalu diajukan lagi): event `diajukan`
    #   (putaran pertama) atau `diajukan_ulang`.
    # - Perlu revisi: putaran +1, event `diajukan_ulang`, submitted_at diperbarui (SLA dihitung ulang).
    # - Sudah menunggu dan penulis menekan Terbitkan lagi: hanya digest, kanal, dan jadwal yang
    #   diperbarui; tanpa event baru dan submitted_at tetap (antrean tidak bisa "dilompati").
    module Submit
      module_function

      def record!(article, requested_published_at: nil)
        review = Opini::ArticleReview.lock.find_or_initialize_by(article_id: article.id)
        kind = event_kind(review)

        review.assign_attributes(
          author_id: article.user_id,
          state: "menunggu_tinjauan",
          channel: Opini::Review.channel_for(article),
          requested_published_at: requested_published_at,
          content_digest: Opini::Review.digest(article),
        )
        if kind
          review.round = review.round.to_i + 1 if review.persisted?
          review.submitted_at = Time.current
        end
        review.save!

        if kind
          event = Opini::ArticleReviewEvent.create!(article_review: review, article_id: article.id,
                                                    actor_id: article.user_id, kind: kind, round: review.round)
          Notifier.enqueue(event) # F7b: konfirmasi in-app; dijalankan setelah transaksi simpan commit
          ReviewerNotifier.enqueue(event) # F7d: lonceng ke peninjau (juga setelah commit)
        end
        review
      end

      def event_kind(review)
        return "diajukan" if review.new_record?
        return if review.menunggu_tinjauan?

        "diajukan_ulang"
      end
    end
  end
end
