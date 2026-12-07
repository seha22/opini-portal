module Opini
  module Review
    # Fork Opini Portal (F7a): kode alasan siap pakai untuk Perlu Revisi/Tolak (rencana F7 bag. 4.3).
    # Teks untuk penulis ada di i18n `opini.review.reasons.<kode>`.
    module Reasons
      CODES = %w[sumber_kurang orisinalitas judul_menyesatkan kanal_tidak_sesuai keterbacaan cover_tidak_layak
                 promosi_terselubung pelanggaran_pedoman terlalu_pendek lainnya].freeze

      module_function

      def valid?(codes)
        list = Array(codes)
        list.any? && (list - CODES).empty?
      end

      def label(code)
        I18n.t("opini.review.reasons.#{code}")
      end

      def options
        CODES.map { |code| [code, label(code)] }
      end
    end
  end
end
