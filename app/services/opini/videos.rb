module Opini
  # Fork Opini Portal (OD-19 Fase 2): daftar video YouTube beranda yang diisi admin (Settings::Opini.video_urls).
  # Hanya ID 11 karakter yang lolos validasi yang dipakai membangun URL; input mentah tidak pernah dirender.
  module Videos
    MAX_VIDEOS = 8
    MAX_TITLE = 100
    VIDEO_ID = /\A[A-Za-z0-9_-]{11}\z/
    YOUTUBE_HOSTS = %w[youtube.com www.youtube.com m.youtube.com].freeze
    NOCOOKIE_HOSTS = %w[youtube-nocookie.com www.youtube-nocookie.com].freeze
    SHORT_HOST = "youtu.be".freeze

    Entry = Struct.new(:id, :vertical, :title) do
      def watch_url = "https://www.youtube.com/watch?v=#{id}"
      def thumbnail_url = "https://img.youtube.com/vi/#{id}/hqdefault.jpg"
    end

    # Validasi ketat input admin (satu baris per video: `URL` atau `URL | Judul`). Mengembalikan baris kanonik.
    def self.parse(input)
      seen = []
      lines = []
      input.to_s.each_line.with_index(1) do |raw, number|
        line = raw.strip
        next if line.empty?

        entry = parse_line(line, number)
        next if seen.include?(entry.id)

        seen << entry.id
        lines << canonical(entry)
      end
      if lines.size > MAX_VIDEOS
        raise ArgumentError, "video_urls berisi maksimal #{MAX_VIDEOS} video (diberikan #{lines.size})"
      end

      lines
    end

    # Entri untuk render dari nilai tersimpan; baris yang tidak valid dilewati (tidak pernah dirender mentah).
    def self.entries(stored)
      seen = []
      Array(stored).filter_map do |line|
        entry = parse_line(line.to_s.strip, 0)
        next if seen.include?(entry.id)

        seen << entry.id
        entry
      rescue ArgumentError
        nil
      end.first(MAX_VIDEOS)
    end

    def self.parse_line(line, number)
      url, title = line.split("|", 2).map(&:strip)
      id, vertical = extract(url, number)
      title = title.presence
      if title
        fail_line(number, "judul maksimal #{MAX_TITLE} karakter") if title.length > MAX_TITLE
        fail_line(number, "judul tidak boleh berisi karakter kontrol") if title.match?(/[[:cntrl:]\p{Cf}]/)
      end
      Entry.new(id, vertical, title)
    end

    def self.canonical(entry)
      base = entry.vertical ? "https://www.youtube.com/shorts/#{entry.id}" : entry.watch_url
      entry.title ? "#{base} | #{entry.title}" : base
    end

    def self.extract(url, number)
      fail_line(number, "URL kosong") if url.blank?
      uri = begin
        URI.parse(url)
      rescue URI::InvalidURIError
        fail_line(number, "URL tidak valid")
      end
      unless uri.is_a?(URI::HTTP) && uri.host && uri.userinfo.nil? && uri.port == uri.default_port
        fail_line(number, "gunakan URL YouTube (http/https) tanpa nama pengguna atau port")
      end

      id, vertical = id_for(uri.host.downcase, uri)
      fail_line(number, "bukan URL video YouTube yang didukung (watch?v=, youtu.be/, shorts/, embed/)") if id.nil?
      fail_line(number, "ID video harus 11 karakter huruf, angka, _ atau -") unless id.match?(VIDEO_ID)

      [id, vertical]
    end

    def self.id_for(host, uri)
      path = uri.path.to_s
      if host == SHORT_HOST
        [path[%r{\A/([^/]+)\z}, 1], false]
      elsif NOCOOKIE_HOSTS.include?(host)
        [path[%r{\A/embed/([^/]+)\z}, 1], false]
      elsif YOUTUBE_HOSTS.include?(host)
        if path == "/watch"
          [URI.decode_www_form(uri.query.to_s).to_h["v"], false]
        elsif (id = path[%r{\A/shorts/([^/]+)\z}, 1])
          [id, true]
        else
          [path[%r{\A/embed/([^/]+)\z}, 1], false]
        end
      end
    rescue ArgumentError
      nil
    end

    def self.fail_line(number, message)
      prefix = number.positive? ? "baris #{number}: " : ""
      raise ArgumentError, "video_urls #{prefix}#{message}"
    end
    private_class_method :parse_line, :canonical, :extract, :id_for, :fail_line
  end
end
