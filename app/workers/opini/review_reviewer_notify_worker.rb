module Opini
  # Fork Opini Portal (F7d): notifikasi lonceng ke peninjau untuk satu event pengajuan.
  # Dijadwalkan setelah commit oleh Opini::Review::ReviewerNotifier.enqueue; idempoten.
  class ReviewReviewerNotifyWorker
    include Sidekiq::Job

    sidekiq_options queue: :low_priority, retry: 5

    def perform(event_id)
      event = Opini::ArticleReviewEvent.find_by(id: event_id)
      return unless event

      Opini::Review::ReviewerNotifier.deliver(event)
    end
  end
end
