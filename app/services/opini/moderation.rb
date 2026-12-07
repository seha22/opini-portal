module Opini
  # Izin membaca catatan kurator di halaman moderasi artikel.
  module Moderation
    module_function

    # @return [String, nil] isi catatan bila `user` boleh membacanya untuk `article`
    def curator_note_for(article, user)
      return unless readable_by?(article, user)

      # Controller moderasi/admin dapat memuat Article dengan kolom terbatas; baca langsung dari DB.
      Article.where(id: article.id).pick(:curator_note).presence
    end

    def readable_by?(article, user)
      return false unless user && article.is_a?(Article) && article.persisted?
      return false if user.spam_or_suspended?

      policy = ArticlePolicy.new(user, article)
      policy.moderate? && (policy.elevated_user? || channel_moderator?(article, user))
    end

    # Baca peran langsung agar pencabutan akses berlaku segera.
    # Aturan kanal dipakai bersama Opini::ChannelModeration (F5b).
    def channel_moderator?(article, user)
      article_channels = Opini::ChannelModeration.channels_for(article)
      return false if article_channels.empty?

      article_channels.intersect?(user.moderator_for_tags_not_cached)
    end
  end
end
