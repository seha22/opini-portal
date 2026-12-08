module Opini
  module WriterBadgeHelper
    def opini_writer_badge(user_id, icon_only: false)
      return unless Opini::WriterBadge.holder?(user_id)

      render "opini/badges/writer_badge", icon_only: icon_only
    end
  end
end
