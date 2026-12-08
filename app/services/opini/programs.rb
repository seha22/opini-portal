module Opini
  # Fork Opini Portal (F10): "Topik Pilihan" (campaign) dan widget "Kegiatan".
  # Topik = Settings::Campaign bawaan Forem (display_name = judul, featured_tags = tag topik [pertama = utama],
  # call_to_action = ajakan, url = tautan opsional, sidebar_enabled = aktif, articles_expiry_time = masa tayang
  # dalam minggu). Kegiatan = model Event bawaan. Tidak ada model/tabel baru.
  # Flag :opini_programs (mati secara bawaan). Flag mati = beranda/editor persis seperti sebelumnya.
  module Programs
    FLAG = :opini_programs
    TOPIC_ARTICLES = 5
    EVENTS_LIMIT = 3
    TTL = 10.minutes
    MAX_TEXT = 200

    # Topic = data tampilan satu topik aktif.
    Topic = Struct.new(:title, :tag, :call_to_action, :url, :weeks, keyword_init: true) do
      def tag_path
        "/t/#{tag}"
      end

      # Editor bawaan Forem mengisi tag dari /new/<tag>.
      def write_path
        "/new/#{tag}"
      end
    end

    module_function

    def enabled?
      FeatureFlag.enabled?(FLAG)
    end

    # Topik aktif: flag nyala + Settings::Campaign.sidebar_enabled + tag utama ada. nil bila tidak.
    def topic
      return unless enabled?
      return unless Settings::Campaign.sidebar_enabled

      main = Array(Settings::Campaign.featured_tags).map { |name| name.to_s.strip.downcase }.compact_blank.first
      return unless main

      Topic.new(title: Settings::Campaign.display_name.to_s.strip.presence || main.tr("-", " "),
                tag: main, call_to_action: Settings::Campaign.call_to_action.to_s.strip,
                url: safe_url(Settings::Campaign.url), weeks: [Settings::Campaign.articles_expiry_time.to_i, 1].max)
    end

    # Tautan opsional hanya diterima bila http(s) atau jalur relatif situs; selain itu diabaikan (cegah javascript:).
    def safe_url(value)
      value = value.to_s.strip
      return if value.blank?
      return value if value.start_with?("/") && !value.start_with?("//") && value.exclude?("\\")

      value if value.match?(%r{\Ahttps?://}i)
    end

    # Token kunci fragment cache; kosong bila flag mati (kunci lama persis sama). Berubah saat Settings::Campaign
    # (yang dipakai topik) berubah, sehingga banner dan sidebar ikut segar tanpa menunggu TTL.
    def cache_token
      return "" unless enabled?

      digest = Digest::SHA1.hexdigest(
        [Settings::Campaign.sidebar_enabled, Settings::Campaign.featured_tags, Settings::Campaign.display_name,
         Settings::Campaign.call_to_action, Settings::Campaign.url, Settings::Campaign.articles_expiry_time].to_json,
      )
      "p#{digest.first(8)}"
    end

    # [article_id, ...] tulisan terbit terbaru bertag utama topik dalam masa tayang. [] bila tak ada topik.
    def topic_article_ids(topic = self.topic, limit: TOPIC_ARTICLES)
      return [] unless topic

      Rails.cache.fetch(["opini-programs-v1", "topic-articles", topic.tag, topic.weeks, limit,
                         RequestStore.store[:subforem_id]], expires_in: TTL) do
        Article.published.full_posts.from_subforem.cached_tagged_with(topic.tag)
          .where("articles.score > ?", Articles::Feeds::Latest::MINIMUM_SCORE)
          .where(published_at: topic.weeks.weeks.ago..Time.current)
          .order(published_at: :desc, id: :desc).limit(limit).ids
      end
    end

    # Event terbit yang belum berakhir, terdekat dulu. Data situs (bukan per-pengguna): aman di fragment cache.
    def upcoming_events(limit: EVENTS_LIMIT)
      return Event.none unless enabled?

      Event.published.where(end_time: Time.current..).order(:start_time, :id).limit(limit)
    end

    # Membuat tag bila belum ada (tag biasa yang disetujui) lalu mengisi Settings::Campaign. Idempoten.
    # Mengembalikan Topic aktif (atau melempar ArgumentError bila masukan tak valid).
    def set_topic!(tag_name:, title: nil, call_to_action: nil, weeks: nil)
      name = tag_name.to_s.strip.downcase.delete_prefix("#")
      raise ArgumentError, "nama tag wajib diisi" if name.blank?

      ensure_tag!(name)
      apply_campaign(name, title, call_to_action, weeks)
      refresh_caches!
      topic || Topic.new(title: Settings::Campaign.display_name, tag: name)
    end

    # Tag biasa yang disetujui (bukan kanal resmi); tag yang sudah ada tidak diubah.
    def ensure_tag!(name)
      tag = Tag.find_or_initialize_by(name: name)
      return unless tag.new_record?

      tag.supported = true
      tag.save!
    rescue ActiveRecord::RecordInvalid => e
      raise ArgumentError, "tag tidak valid: #{e.record.errors.full_messages.to_sentence}"
    end

    # Tag yang sama: bidang yang tidak diisi dibiarkan. Tag berganti: judul/ajakan lama dikosongkan agar tidak
    # menempel pada topik baru (judul kosong => memakai nama tag).
    def apply_campaign(name, title, call_to_action, weeks)
      changed = Array(Settings::Campaign.featured_tags).first != name
      Settings::Campaign.featured_tags = [name]
      Settings::Campaign.display_name = title.to_s.strip.first(MAX_TEXT) if title.present? || changed
      if call_to_action.present? || changed
        Settings::Campaign.call_to_action = call_to_action.to_s.strip.first(MAX_TEXT)
      end
      Settings::Campaign.articles_expiry_time = weeks.to_i if weeks.to_i.positive?
      Settings::Campaign.sidebar_enabled = true
    end
    private_class_method :apply_campaign, :ensure_tag!

    def topic_off!
      Settings::Campaign.sidebar_enabled = false
      refresh_caches!
    end

    # Beranda di-cache di edge; dipanggil saat flag/topik berubah.
    def refresh_caches!
      EdgeCache::PurgeByKey.call(%w[main_app_home_page opini-home], fallback_paths: ["/"]) unless Rails.env.development?
    end

    def flag_line
      state = if enabled?
                "nyala"
              else
                FeatureFlag.exist?(FLAG) ? "mati" : "mati (belum dibuat)"
              end
      "flag #{FLAG}: #{state}"
    end

    def status_lines
      tags = Array(Settings::Campaign.featured_tags)
      active = if Settings::Campaign.sidebar_enabled && tags.any?
                 "aktif di pengaturan Campaign: \"#{Settings::Campaign.display_name}\" tag=#{tags.first} " \
                   "masa tayang=#{Settings::Campaign.articles_expiry_time} minggu"
               else
                 "tidak ada topik aktif (sidebar_enabled mati atau tag kosong)"
               end
      upcoming = Event.published.where(end_time: Time.current..).count
      [flag_line, "topik: #{active}", "kegiatan: #{upcoming} event terbit belum berakhir (tampil maks #{EVENTS_LIMIT})"]
    end
  end
end
