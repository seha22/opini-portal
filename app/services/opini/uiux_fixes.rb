module Opini
  # Fork Opini Portal (UX1+): perbaikan konten hasil audit UI/UX yang menyentuh isi database
  # (Pages, artikel, NavigationLink). Dijalankan lewat `opini:uiux:apply` setelah deploy, bukan saat migrasi.
  # Setiap LANGKAH idempoten (kedua kali: "tidak ada perubahan"), mendukung dry-run, dan hanya memakai
  # jalur model bawaan (save!) supaya body_html dirender ulang dan cache dibersihkan.
  # Fase berikutnya menambah LANGKAH baru ke STEPS.
  class UiuxFixes
    DRAFT_BANNER = "> **DRAFT — menunggu review pemilik portal. Bukan teks hukum final.**".freeze
    BANNER_SLUGS = %w[
      about code-of-conduct terms privacy contact kriteria-kurasi program-topik lencana-penulis-terpercaya
    ].freeze

    SEHA_USERNAME = "seha".freeze
    SEHA_SLUG_PREFIX = "penguatan-layanan-primer-hingga-imunisasi-heksavalen".freeze
    INTERNAL_NOTE_PREFIX = "Catatan Sebelum Menekan".freeze

    STEPS = %i[strip_draft_banners strip_seha_internal_note].freeze

    BANNER_PATTERN = /^[ \t]*#{Regexp.escape(DRAFT_BANNER)}[ \t]*\r?\n(?:[ \t]*\r?\n)*/
    HEADING_PATTERN = /\A {0,3}(\#{1,6})[ \t]+(.*?)[ \t]*\z/
    FENCE_PATTERN = /\A {0,3}(```|~~~)/
    RULE_PATTERN = /\A {0,3}-{3,}[ \t]*\z/

    def self.call(dry_run: false, io: $stdout)
      new(dry_run: dry_run, io: io).call
    end

    def self.status(io: $stdout)
      new(dry_run: true, io: io, status: true).call
    end

    # Menghapus bagian "Catatan Sebelum Menekan ..." dari teks markdown. Mengembalikan
    # [teks_baru, potongan_yang_dihapus] atau nil bila heading tidak ada. Fungsi murni (mudah diuji).
    def self.remove_internal_note(markdown)
      lines = markdown.to_s.split("\n", -1)
      start = note_heading_index(lines)
      return unless start

      level = lines[start].strip[/\A#+/].size
      finish = section_end(lines, start, level)
      from = rule_before(lines, start) || start
      removed = lines[from...finish].join("\n")
      before = lines[0...from]
      before.pop while before.any? && before.last.strip.empty?
      after = lines[finish..] || []
      after.shift while after.any? && after.first.strip.empty?
      rebuilt = if after.empty?
                  before
                else
                  before.empty? ? after : before + [""] + after
                end
      text = rebuilt.join("\n")
      text += "\n" if markdown.end_with?("\n") && !text.empty? && !text.end_with?("\n")
      [text, removed.strip]
    end

    def self.note_heading_index(lines)
      in_fence = false
      lines.each_with_index do |line, index|
        in_fence = !in_fence if line.match?(FENCE_PATTERN)
        next if in_fence

        match = line.chomp("\r").match(HEADING_PATTERN)
        next unless match

        text = match[2].delete("*_").strip
        return index if text.start_with?(INTERNAL_NOTE_PREFIX)
      end
      nil
    end

    def self.section_end(lines, start, level)
      in_fence = false
      ((start + 1)...lines.size).each do |index|
        line = lines[index]
        in_fence = !in_fence if line.match?(FENCE_PATTERN)
        next if in_fence

        match = line.chomp("\r").match(HEADING_PATTERN)
        return index if match && match[1].size <= level
      end
      lines.size
    end

    # Pemisah `---` yang berdiri sendiri tepat sebelum heading (boleh dipisah baris kosong). Baris di atasnya
    # harus kosong atau awal dokumen, supaya garis bawah heading setext dan penutup front matter tidak terhapus.
    def self.rule_before(lines, start)
      index = start - 1
      index -= 1 while index >= 0 && lines[index].strip.empty?
      return unless index >= 0 && lines[index].chomp("\r").match?(RULE_PATTERN)
      # index 0 bisa pembuka front matter; baris di atasnya harus kosong (bukan setext/penutup front matter)
      return if index.zero? || !lines[index - 1].strip.empty?

      index
    end

    private_class_method :note_heading_index, :section_end, :rule_before

    def initialize(dry_run: false, io: $stdout, status: false)
      @dry_run = dry_run
      @status = status
      @io = io
      @pending = 0
    end

    # Mengembalikan jumlah perubahan yang diterapkan (apply) atau yang masih tertunda (dry-run/status).
    def call
      mode = if @status then "status"
             elsif @dry_run then "dry-run, tidak ada yang disimpan"
             else
               "terapkan"
             end
      say "mulai (#{mode})"
      STEPS.each { |step| __send__(step) }
      summary
      @pending
    end

    private

    attr_reader :io

    def say(message)
      io.puts("[opini:uiux] #{message}")
    end

    def summary
      if @pending.zero?
        say "tidak ada perubahan"
      elsif @status
        say "#{@pending} perubahan masih perlu diterapkan (jalankan `bin/rails opini:uiux:apply`)"
      elsif @dry_run
        say "#{@pending} perubahan akan diterapkan (dry-run, tidak ada yang disimpan)"
      else
        say "#{@pending} perubahan diterapkan"
      end
    end

    def verb_pending
      @status ? "perlu diterapkan" : "akan diubah"
    end

    # UX-01a: hapus HANYA baris banner DRAFT dari 8 halaman bantuan/tata kelola.
    def strip_draft_banners
      BANNER_SLUGS.each do |slug|
        page = Page.find_by(slug: slug, subforem_id: nil)
        if page.nil?
          say "strip_draft_banners: page #{slug} belum ada, dilewati"
        elsif !page.body_markdown.to_s.match?(BANNER_PATTERN)
          say "strip_draft_banners: page #{slug} tidak ada perubahan"
        else
          @pending += 1
          next say("strip_draft_banners: page #{slug} #{verb_pending} (banner DRAFT dihapus)") if @dry_run

          page.body_markdown = page.body_markdown.sub(BANNER_PATTERN, "")
          page.save!
          say "strip_draft_banners: page #{slug} banner DRAFT dihapus"
        end
      rescue ActiveRecord::RecordInvalid => e
        @pending -= 1
        say "strip_draft_banners: GAGAL page #{slug}: #{e.message}"
      end
    end

    # UX-01b: hapus bagian "Catatan Sebelum Menekan Terbitkan" dari artikel sorotan Seha, tidak ada yang lain.
    def strip_seha_internal_note
      user = User.find_by(username: SEHA_USERNAME)
      return say("strip_seha_internal_note: user #{SEHA_USERNAME} tidak ada, dilewati") unless user

      articles = user.articles.published
        .where("articles.slug LIKE ?", "#{Article.sanitize_sql_like(SEHA_SLUG_PREFIX)}%").to_a
      return say("strip_seha_internal_note: artikel tidak ditemukan, dilewati") if articles.empty?

      articles.each { |article| strip_note_from(article) }
    end

    def strip_note_from(article)
      result = self.class.remove_internal_note(article.body_markdown)
      return say("strip_seha_internal_note: #{article.slug} tidak ada perubahan") unless result

      text, removed = result
      @pending += 1
      # Teks lengkap yang dihapus selalu dicetak (dry-run dan apply) supaya bisa diaudit dan dipulihkan manual.
      say "strip_seha_internal_note: #{article.slug} #{@dry_run ? "#{verb_pending}; " : ''}" \
          "menghapus #{removed.lines.size} baris, teks lengkap: #{removed.inspect}"
      return if @dry_run

      if save_without_touching_dates(article, text)
        say "strip_seha_internal_note: #{article.slug} bagian catatan dihapus"
      else
        @pending -= 1
        say "strip_seha_internal_note: GAGAL #{article.slug}: judul/tag/status akan berubah " \
            "(front matter lama di body); dibatalkan, tidak ada yang disimpan"
      end
    rescue ActiveRecord::RecordInvalid => e
      @pending -= 1
      say "strip_seha_internal_note: GAGAL #{article.slug}: #{e.message}"
    end

    # Mengembalikan false (dan membatalkan transaksi) bila judul, tag, atau status terbit ikut berubah karena
    # front matter lama di body_markdown ditimpa balik ke kolom.
    def save_without_touching_dates(article, text)
      before = article.slice(:title, :cached_tag_list, :published).symbolize_keys
      dates = article.slice(:published_at, :edited_at).symbolize_keys
      ok = false
      Article.transaction do
        article.body_markdown = text
        article.save! # after_save :bust_cache membersihkan cache artikel
        raise ActiveRecord::Rollback if article.slice(:title, :cached_tag_list, :published).symbolize_keys != before

        restore = dates.reject { |key, value| article.public_send(key) == value }
        article.update_columns(restore) if restore.any?
        ok = true
      end
      ok
    end
  end
end
