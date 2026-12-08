module Opini
  module ArticleKindsHelper
    def opini_kind_label(article)
      return unless article.has_attribute?(:opini_kind) && ArticleKinds::KINDS.include?(article.opini_kind)

      label = t("opini.kinds.options").fetch(article.opini_kind.to_sym)
      tag.span(label, class: "opini-kind opini-kind--#{article.opini_kind}")
    end

    def opini_source_link(source)
      uri = URI.parse(source)
      link_to(source, source, rel: "nofollow ugc noopener") if uri.is_a?(URI::HTTP) && uri.host.present?
    rescue URI::InvalidURIError
      nil
    end
  end
end
