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

    # Fork Opini Portal (OD-19 Fase 2): rake memecah argumen di koma. Untuk video_urls, argumen yang diawali
    # http(s):// dianggap video baru (baris baru); sisanya disambung lagi dengan koma sebagai bagian judul.
    def self.join_rake_args(key, parts)
      return parts.join(",") unless key == "video_urls"

      parts.each_with_object(+"") do |part, text|
        text << (part.match?(%r{\Ahttps?://}i) ? "\n" : ",") unless text.empty?
        text << part
      end
    end

    # Fork Opini Portal (OD-19): batas dan format kunci daftar tag kurasi beranda.
    TAG_LIST_LIMITS = { "story_tags" => 12, "liputan_tags" => 3, "topic_tags" => 12 }.freeze
    TAG_SLUG = /\A[a-z0-9]{1,30}\z/

    def self.parse(key, input)
      return parse_tag_list(key, input) if TAG_LIST_LIMITS.key?(key)

      case key
      when "video_urls"
        Videos.parse(input) # Fork Opini Portal (OD-19 Fase 2)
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

    # Slug tag dipisah spasi/koma/baris baru; huruf kecil, tanpa "#", duplikat dibuang. Keberadaan tag di DB
    # tidak diperiksa di sini (tag yang tidak ada di-skip saat render; admin diberi peringatan).
    def self.parse_tag_list(key, input)
      limit = TAG_LIST_LIMITS.fetch(key)
      slugs = input.to_s.split(/[\s,]+/).map { |slug| slug.delete_prefix("#").downcase }.compact_blank.uniq
      raise ArgumentError, "#{key} berisi maksimal #{limit} tag (diberikan #{slugs.size})" if slugs.size > limit

      invalid = slugs.grep_v(TAG_SLUG)
      if invalid.any?
        raise ArgumentError, "#{key}: slug tag hanya boleh huruf kecil dan angka (maks 30 karakter), " \
                             "tidak valid: #{invalid.join(', ')}"
      end

      slugs
    end
    private_class_method :parse_tag_list
  end
end
