module Opini
  module Config
    SURROGATE_KEY = "opini-channel-bar".freeze
    LOCK_KEY = 8_202_004

    def self.cache_token
      ActiveSupport::Digest.hexdigest(Settings::Opini.to_h.to_json)
    end

    def self.set(key, input)
      value = parse(key, input)
      changed = Settings::Opini.transaction do
        # Baris global memakai subforem_id NULL dan tidak dilindungi indeks unik.
        Settings::Opini.connection.execute("SELECT pg_advisory_xact_lock(#{LOCK_KEY})")
        Settings::Opini.clear_cache
        next false if Settings::Opini.public_send(key) == value

        Settings::Opini.public_send(:"set_#{key}", value)
        true
      end
      refresh_edge_cache unless Rails.env.local?
      changed
    end

    # Menjalankan ulang nilai yang sama dapat mengulangi purge jika edge gagal sementara.
    def self.refresh_edge_cache
      paths = ["/", *Channels.slugs.map { |slug| "/t/#{slug}" }]
      EdgeCache::PurgeByKey.call([SURROGATE_KEY, "main_app_home_page", "opini-home"], fallback_paths: paths)
    end
    private_class_method :refresh_edge_cache

    def self.parse(key, input)
      case key
      when "primary_channels"
        slugs = input.to_s.split(/[\s,]+/).compact_blank
        if slugs.size != 6 || slugs.uniq.size != 6 || (slugs - Channels.slugs).any?
          raise ArgumentError, "primary_channels harus berisi enam slug kanal resmi yang berbeda " \
                               "(#{Channels.slugs.join(', ')})"
        end

        slugs
      when "ranking_widgets_min_articles"
        unless input.to_s.match?(/\A\d+\z/)
          raise ArgumentError, "ranking_widgets_min_articles harus bilangan bulat nol atau lebih"
        end

        input.to_i
      else
        raise ArgumentError, "Pengaturan tidak dikenal. Pilih #{Settings::Opini.keys.join(', ')}"
      end
    end
    private_class_method :parse
  end
end
