module Opini
  module Review
    # Fork Opini Portal (F7a): Perlu Revisi. Penulis memperbaiki lalu menekan Terbitkan/Ajukan ulang.
    module RequestRevision
      module_function

      # @return [Opini::Review::Result]
      def call(reviewer, article, reason_codes:, note:, internal_note: nil, digest: nil)
        FeedbackDecision.call("perlu_revisi", reviewer, article, reason_codes: reason_codes, note: note,
                                                                 internal_note: internal_note, digest: digest)
      end
    end
  end
end
