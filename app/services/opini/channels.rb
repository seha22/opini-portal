module Opini
  # Akses ke 9 kanal terkurasi (definisi kanonik ada di Opini::Setup::CHANNELS).
  module Channels
    CACHE_TTL = 1.hour
    TAG_COLUMNS = %i[id name pretty_name bg_color_hex text_color_hex].freeze

    def self.slugs
      Opini::Setup::CHANNELS.pluck(:slug)
    end

    def self.tag_ids
      ordered_ids
    end

    # Tag kanal sesuai urutan CHANNELS; yang belum dibuat (belum opini:setup) dilewati.
    def self.tags
      by_id = Tag.where(id: ordered_ids).select(*TAG_COLUMNS).index_by(&:id)
      ordered_ids.filter_map { |id| by_id[id] }
    end

    def self.channel_for(article)
      (article.cached_tag_list_array & slugs).min_by { |slug| slugs.index(slug) }
    end

    # ID disimpan di Rails.cache (bukan objek AR), diurutkan sesuai CHANNELS.
    def self.ordered_ids
      Rails.cache.fetch(Opini::Home.cache_key("channel-tag-ids"), expires_in: CACHE_TTL) do
        ids = Tag.where(name: slugs).pluck(:name, :id).to_h
        slugs.filter_map { |slug| ids[slug] }
      end
    end
    private_class_method :ordered_ids
  end
end
