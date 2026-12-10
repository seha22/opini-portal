module Opini
  # Akses ke 9 kanal terkurasi (definisi kanonik ada di Opini::Setup::CHANNELS).
  module Channels
    CACHE_TTL = 1.hour
    TAG_COLUMNS = %i[id name pretty_name bg_color_hex text_color_hex].freeze

    def self.slugs
      @slugs ||= Opini::Setup::CHANNELS.pluck(:slug).freeze
    end

    def self.tag_ids
      ordered_ids
    end

    # Tag kanal sesuai urutan CHANNELS; yang belum dibuat (belum opini:setup) dilewati.
    def self.tags
      ids = ordered_ids
      by_id = Tag.where(id: ids).select(*TAG_COLUMNS).index_by(&:id)
      ids.filter_map { |id| by_id[id] }
    end

    # Fork Opini Portal (UX4, T-07): apakah tag adalah kanal resmi (dasar kartu editorial di /t/<kanal>).
    def self.official?(tag)
      tag.present? && tag_ids.include?(tag.id)
    end

    def self.channel_for(article)
      (slugs & article.cached_tag_list_array).first
    end

    # ID disimpan di Rails.cache (bukan objek AR), diurutkan sesuai CHANNELS.
    def self.ordered_ids
      Rails.cache.fetch(Opini::Home.cache_key("channel-tag-ids"), expires_in: CACHE_TTL, skip_nil: true) do
        ids = Tag.where(name: slugs).pluck(:name, :id).to_h
        slugs.filter_map { |slug| ids[slug] }.presence
      end || []
    end
    private_class_method :ordered_ids
  end
end
