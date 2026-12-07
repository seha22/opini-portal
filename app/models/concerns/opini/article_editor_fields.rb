module Opini
  # Kolom & validasi tambahan Article untuk editor Opini (F4).
  # - main_image_caption / curator_note: teks polos, panjang dibatasi, selalu aktif (kolom baru).
  # - Kanal utama wajib saat terbit, hanya bila flag :opini_editor menyala; tidak menyentuh artikel
  #   lama yang tidak berubah tag/status publikasinya.
  module ArticleEditorFields
    extend ActiveSupport::Concern

    included do
      before_validation :opini_normalize_editor_fields
      validate :opini_validate_editor_fields
      validate :opini_validate_channel, if: :opini_channel_required?
    end

    private

    # Artikel yang dimuat dengan `select(...)` terbatas (mis. controller admin) tak punya kolom baru.
    def opini_columns_loaded?
      has_attribute?(:main_image_caption) && has_attribute?(:curator_note)
    end

    def opini_normalize_editor_fields
      return unless opini_columns_loaded?

      if main_image_caption_changed?
        self.main_image_caption = Opini::Editor.plain_text(main_image_caption)
      end
      return unless curator_note_changed?

      self.curator_note = Opini::Editor.plain_text(curator_note, keep_newlines: true)
    end

    def opini_validate_editor_fields
      return unless opini_columns_loaded?

      opini_check_length(:caption_too_long, main_image_caption, Opini::Editor::MAX_CAPTION)
      opini_check_length(:note_too_long, curator_note, Opini::Editor::MAX_CURATOR_NOTE)
      return unless Opini::Editor.enabled? && will_save_change_to_description?

      opini_check_length(:lead_too_long, description, Opini::Editor::MAX_LEAD)
    end

    def opini_check_length(key, value, max)
      return unless value.to_s.length > max

      errors.add(:base, I18n.t("views.opini.editor.errors.#{key}", max: max))
    end

    # F7: artikel yang ditahan gerbang tinjauan (published dikembalikan ke false) tetap wajib berkanal,
    # supaya persetujuan nanti tidak gagal validasi.
    def opini_channel_required?
      return false unless Opini::Editor.enabled? && full_post? && feed_source_url.blank?
      return true if opini_review_staged?

      published? && (new_record? || will_save_change_to_published? || opini_channel_removed?)
    end

    # Artikel terbit yang tadinya punya kanal lalu kehilangannya. Artikel lama tanpa kanal tidak dipaksa
    # (selaras dengan editor), dan penghapusan kanal oleh moderator lewat tag adjustment dikecualikan
    # agar TagAdjustmentCreationService (`update!`) tidak melempar error.
    def opini_channel_removed?
      return false if (Opini::Channels.slugs & cached_tag_list_array).none?
      return false if (Opini::Channels.slugs & tag_list.to_a).any?

      !TagAdjustment.exists?(article_id: id, status: "committed", adjustment_type: "removal")
    end

    def opini_validate_channel
      return if (Opini::Channels.slugs & tag_list.to_a).any?

      errors.add(:base, I18n.t("views.opini.editor.errors.channel_required"))
    end
  end
end
