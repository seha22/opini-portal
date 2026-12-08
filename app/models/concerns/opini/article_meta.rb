module Opini
  module ArticleMeta
    extend ActiveSupport::Concern

    included do
      before_validation :normalize_opini_unverified, if: :opini_article_meta_applicable?
      validate :validate_opini_article_meta, if: :opini_article_meta_applicable?
    end

    private

    def opini_article_meta_applicable?
      full_post? && Opini::ArticleKinds.enabled?
    end

    def normalize_opini_unverified
      self.opini_unverified = opini_kind == "fakta" && opini_unverified?
    end

    def validate_opini_article_meta
      requires_kind = opini_publication_requested? || (published? && opini_kind_in_database.present?)
      if requires_kind && opini_kind.blank?
        errors.add(:base, I18n.t("opini.kinds.errors.kind_required"))
      elsif opini_kind.present? && Opini::ArticleKinds::KINDS.exclude?(opini_kind)
        errors.add(:base, I18n.t("opini.kinds.errors.invalid_kind"))
      end

      validate_opini_sources
      validate_opini_origin
    end

    def opini_publication_requested?
      (published? && will_save_change_to_published?) || opini_review_staged?
    end

    def validate_opini_sources
      if opini_sources.to_s.include?("\u0000")
        errors.add(:base, I18n.t("opini.kinds.errors.source_invalid_character"))
        return
      end

      lines = opini_sources.to_s.lines(chomp: true)
      if lines.length > Opini::ArticleKinds::MAX_SOURCES
        errors.add(:base, I18n.t("opini.kinds.errors.too_many_sources", count: Opini::ArticleKinds::MAX_SOURCES))
      end
      if lines.any? { |line| line.length > Opini::ArticleKinds::MAX_SOURCE_LENGTH }
        errors.add(:base, I18n.t("opini.kinds.errors.source_too_long", count: Opini::ArticleKinds::MAX_SOURCE_LENGTH))
      end
      return unless opini_kind == "fakta"

      if opini_unverified && opini_sources.present?
        errors.add(:base, I18n.t("opini.kinds.errors.unverified_with_sources"))
      elsif !opini_unverified && opini_sources.blank? && (published? || opini_publication_requested?)
        errors.add(:base, I18n.t("opini.kinds.errors.sources_required"))
      end
    end

    def validate_opini_origin
      raw = opini_responds_to_id_before_type_cast
      return if raw.nil? || raw == ""

      if Opini::ArticleKinds.valid_id?(raw) && opini_responds_to_id != id
        return unless will_save_change_to_opini_responds_to_id? || opini_publication_requested?
        return if Opini::ArticleKinds.public_articles.exists?(id: opini_responds_to_id)
      end

      errors.add(:base, I18n.t("opini.kinds.errors.invalid_origin"))
    end
  end
end
