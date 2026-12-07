module Opini
  # Fork Opini Portal (F5b): izin moderasi komentar (hide/unhide) dan kunci diskusi bagi tag moderator
  # kanal resmi, hanya untuk artikel di kanal mereka. Dikendalikan flag :opini_channel_mod;
  # flag mati = perilaku upstream.
  #
  # Aturan kanal: moderator cukup memegang peran untuk SALAH SATU tag kanal resmi yang dipasang pada
  # artikel (konsisten dengan akses catatan kurator F5, lihat Opini::Moderation). Artikel tanpa tag
  # kanal resmi tidak dapat dimoderasi lewat jalur ini. Peran dibaca langsung (bukan dari cache) agar
  # pencabutan berlaku seketika; `trusted` saja tidak cukup.
  module ChannelModeration
    FLAG = :opini_channel_mod

    module_function

    def enabled?
      FeatureFlag.enabled?(FLAG)
    end

    # Kanal resmi yang terpasang pada artikel (urutan CHANNELS).
    # Commentable non-artikel (tanpa daftar tag) menghasilkan [].
    def channels_for(article)
      return [] unless article.respond_to?(:cached_tag_list_array)

      Opini::Channels.slugs & article.cached_tag_list_array
    end

    # Berbagi aturan kanal dengan Opini::Moderation.channel_moderator? (tanpa pengecekan flag/spam).
    def allowed?(user, article)
      return false unless enabled?
      return false unless user && article.is_a?(Article) && article.persisted?
      return false if user.spam_or_suspended?

      Opini::Moderation.channel_moderator?(article, user)
    end
  end
end
