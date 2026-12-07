module Opini
  # Fork Opini Portal (F7b): kirim notifikasi in-app + email tinjauan untuk satu event.
  # Dijadwalkan setelah commit oleh Opini::Review::Notifier.enqueue.
  class ReviewNotifyWorker
    include Sidekiq::Job

    sidekiq_options queue: :low_priority, retry: 5

    def perform(event_id)
      event = Opini::ArticleReviewEvent.find_by(id: event_id)
      return unless event

      Opini::Review::Notifier.deliver(event)
    end
  end
end
