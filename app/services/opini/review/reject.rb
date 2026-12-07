module Opini
  module Review
    # Fork Opini Portal (F7a): Tolak. Final untuk artikel ini (gerbang menolak terbit) dan menahan graduasi.
    module Reject
      module_function

      # @return [Opini::Review::Result]
      def call(reviewer, article, reason_codes:, note:, internal_note: nil, digest: nil)
        FeedbackDecision.call("ditolak", reviewer, article, reason_codes: reason_codes, note: note,
                                                            internal_note: internal_note, digest: digest)
      end
    end
  end
end
