module Opini
  module Review
    # Fork Opini Portal (F7a): ringkasan status untuk `opini:review:status` dan laporan `opini:setup`.
    module Status
      module_function

      def flag_line
        state = if FeatureFlag.enabled?(FLAG)
                  "nyala"
                else
                  FeatureFlag.exist?(FLAG) ? "mati" : "mati (belum dibuat)"
                end
        line = "flag #{FLAG}: #{state}"
        line += "; #{ENV_SWITCH}=false (gerbang nonaktif)" if ENV[ENV_SWITCH] == "false"
        line
      end

      def lines
        counts = Opini::ArticleReview.group(:state).count
        [flag_line] +
          Opini::ArticleReview::STATES.map { |state| "#{state}: #{counts.fetch(state, 0)}" } +
          ["penulis lulus: #{graduated_count}"]
      end

      def graduated_count
        Role.where(name: TRUST_ROLE.to_s).joins("INNER JOIN users_roles ON users_roles.role_id = roles.id").count
      end
    end
  end
end
