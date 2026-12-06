module Opini
  # Halaman baca artikel (F3). Toggle lewat Feature Flag :opini_article
  # (admin > Feature Flags); default mati => tampilan bawaan Forem utuh.
  # Catatan: sengaja bukan `Opini::Article` agar tidak menutupi konstanta ::Article
  # di dalam namespace Opini.
  module Reading
    FLAG = :opini_article
    RELATED_LIMIT = 4
    AUTHOR_LIMIT = 3
    TTL = 30.minutes

    def self.enabled?
      FeatureFlag.enabled?(FLAG)
    end

    # ID artikel terkait: kanal yang sama dulu, lalu tag lain milik artikel, lalu terpopuler.
    # Yang disimpan di cache hanya array ID; kunci memuat id + updated_at artikel.
    def self.related_ids(article, limit: RELATED_LIMIT)
      Rails.cache.fetch(cache_key("related", article, limit), expires_in: TTL) do
        compute_related_ids(article, limit)
      end
    end

    # Tulisan terbaru lain dari penulis yang sama.
    def self.author_ids(article, limit: AUTHOR_LIMIT)
      Rails.cache.fetch(cache_key("author", article, limit), expires_in: TTL) do
        published_scope.where(user_id: article.user_id).where.not(id: article.id)
          .order(published_at: :desc, id: :desc).limit(limit).ids
      end
    end

    def self.cache_key(kind, article, limit)
      ["opini-reading-v1", RequestStore.store[:subforem_id], kind, article.id, article.updated_at.to_i, limit].join("/")
    end
    private_class_method :cache_key

    def self.published_scope
      Article.published.from_subforem.where("articles.score > ?", Articles::Feeds::Latest::MINIMUM_SCORE)
    end
    private_class_method :published_scope

    def self.compute_related_ids(article, limit)
      ids = []
      channel = Opini::Channels.channel_for(article)
      [channel, *article.cached_tag_list_array].compact.uniq.each do |tag|
        break if ids.size >= limit

        ids += ranked(published_scope.cached_tagged_with(tag), article, ids, limit - ids.size)
      end
      ids += ranked(published_scope, article, ids, limit - ids.size) if ids.size < limit
      ids
    end
    private_class_method :compute_related_ids

    def self.ranked(scope, article, taken, take)
      scope.where.not(id: [article.id, *taken]).order(score: :desc, id: :desc).limit(take).ids
    end
    private_class_method :ranked
  end
end
