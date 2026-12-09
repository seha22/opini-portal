module Opini
  module ArticleKindsHelper
    def opini_kind_label(article)
      return unless article.has_attribute?(:opini_kind) && ArticleKinds::KINDS.include?(article.opini_kind)

      label = t("opini.kinds.options").fetch(article.opini_kind.to_sym)
      classes = "opini-kind opini-kind--#{article.opini_kind}"
      # Fork Opini Portal (UX2): Fakta tanpa sumber terverifikasi diberi penanda agar tidak bertentangan
      # dengan peringatan di blok Sumber. Tetap satu span.
      if article.opini_kind == "fakta" && article.has_attribute?(:opini_unverified) && article.opini_unverified
        label = t("opini.kinds.label_unverified", kind: label)
        classes += " opini-kind--unverified"
      end
      tag.span(label, class: classes)
    end

    def opini_source_link(source)
      uri = URI.parse(source)
      link_to(source, source, rel: "nofollow ugc noopener") if uri.is_a?(URI::HTTP) && uri.host.present?
    rescue URI::InvalidURIError
      nil
    end
  end
end
