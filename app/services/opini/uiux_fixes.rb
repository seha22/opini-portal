module Opini
  # Fork Opini Portal (UX1+): perbaikan konten hasil audit UI/UX yang menyentuh isi database
  # (Pages, artikel, NavigationLink). Dijalankan lewat `opini:uiux:apply` setelah deploy, bukan saat migrasi.
  # Setiap LANGKAH idempoten (kedua kali: "tidak ada perubahan"), mendukung dry-run, dan hanya memakai
  # jalur model bawaan (save!) supaya body_html dirender ulang dan cache dibersihkan.
  # Fase berikutnya menambah LANGKAH baru ke STEPS.
  class UiuxFixes
    # UX6 (T-01): langkah https_asset_urls dan logo_aspect_ratio ada di UiuxFixes::HttpsAssets.
    include HttpsAssets

    DRAFT_BANNER = "> **DRAFT — menunggu review pemilik portal. Bukan teks hukum final.**".freeze
    BANNER_SLUGS = %w[
      about code-of-conduct terms privacy contact kriteria-kurasi program-topik lencana-penulis-terpercaya
    ].freeze

    SEHA_USERNAME = "seha".freeze
    SEHA_SLUG_PREFIX = "penguatan-layanan-primer-hingga-imunisasi-heksavalen".freeze
    INTERNAL_NOTE_PREFIX = "Catatan Sebelum Menekan".freeze

    # UX2 (UX-06e): istilah tunggal "Pedoman Komunitas" (sebelumnya "Pedoman Komunitas & Komentar").
    PEDOMAN_SLUG = "code-of-conduct".freeze
    PEDOMAN_OLD_TITLE = "Pedoman Komunitas & Komentar".freeze
    PEDOMAN_NEW_TITLE = "Pedoman Komunitas".freeze

    # UX3 (UX-03c): tautan footer ganda ke /t/hiburan; entri kanonik dari Opini::Setup tidak pernah dihapus.
    HIBURAN_URL = "/t/hiburan".freeze
    HIBURAN_DUPLICATE_NAME = "Hiburan & Sport".freeze
    HIBURAN_CANONICAL_NAME = "Hiburan & Komunitas".freeze

    # UX3 (T-02): halaman bantuan program yang ditautkan dari footer (section other) bila Page-nya ada.
    HELP_PAGES = [
      Opini::Setup::CURATION_PAGE, Opini::Setup::PROGRAMS_PAGE, Opini::Setup::BADGES_PAGE
    ].freeze

    # UX5: heading "# Pedoman Komunitas & Komentar <nama situs>" di body Page code-of-conduct (hanya baris heading).
    PEDOMAN_HEADING_PATTERN = /^# #{Regexp.escape(PEDOMAN_OLD_TITLE)}(?=[ \t]|\r?$)/

    # Cocokkan hanya butir kanonik terdahulu tepat di bawah heading bantuan.
    PROGRAM_TOPIC_OLD_LINES = Regexp.union(
      "- Buka tombol **Tulis tentang topik ini** di beranda; editor akan terisi tag topik.",
      "- Buka **Tulis** di header dan tambahkan tag topik di editor.",
    )
    PROGRAM_TOPIC_OLD_INSTRUCTIONS =
      /^## Cara Ikut Topik Pilihan\r?\n\K#{PROGRAM_TOPIC_OLD_LINES}(?=\r?$)/

    STEPS = %i[
      strip_draft_banners strip_seha_internal_note rename_pedoman rename_pedoman_heading
      remove_duplicate_hiburan_nav explain_article_kinds link_help_pages https_asset_urls logo_aspect_ratio
      update_program_topic_instructions
    ].freeze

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

    # UX-06e: Page code-of-conduct dan tautan navigasinya diganti nama. Hanya record yang ada diubah (tidak
    # membuat tautan baru). Isi badan Page tidak disentuh. Bila tautan berjudul baru sudah ada di subforem yang
    # sama, tautan lama dihapus supaya tidak ganda.
    def rename_pedoman
      rename_pedoman_page
      rename_pedoman_links
    end

    def rename_pedoman_page
      page = Page.find_by(slug: PEDOMAN_SLUG, subforem_id: nil)
      return say("rename_pedoman: page #{PEDOMAN_SLUG} belum ada, dilewati") unless page
      return say("rename_pedoman: page #{PEDOMAN_SLUG} tidak ada perubahan") unless page.title == PEDOMAN_OLD_TITLE

      @pending += 1
      new_title = PEDOMAN_NEW_TITLE.inspect
      return say("rename_pedoman: page #{PEDOMAN_SLUG} #{verb_pending} (judul menjadi #{new_title})") if @dry_run

      page.title = PEDOMAN_NEW_TITLE
      page.save!
      say "rename_pedoman: page #{PEDOMAN_SLUG} judul diganti menjadi #{new_title}"
    rescue ActiveRecord::RecordInvalid => e
      @pending -= 1
      say "rename_pedoman: GAGAL page #{PEDOMAN_SLUG}: #{e.message}"
    end

    def rename_pedoman_links
      urls = ["/#{PEDOMAN_SLUG}", URL.url("/#{PEDOMAN_SLUG}")]
      links = NavigationLink.where(name: PEDOMAN_OLD_TITLE, url: urls).to_a
      return say("rename_pedoman: tautan navigasi tidak ada perubahan") if links.empty?

      links.each { |link| rename_pedoman_link(link, urls) }
    end

    def rename_pedoman_link(link, urls)
      duplicate = NavigationLink.exists?(name: PEDOMAN_NEW_TITLE, url: urls, subforem_id: link.subforem_id)
      new_title = PEDOMAN_NEW_TITLE.inspect
      action = duplicate ? "dihapus (sudah ada tautan #{new_title})" : "diganti nama menjadi #{new_title}"
      @pending += 1
      return say("rename_pedoman: tautan ##{link.id} #{link.url} #{verb_pending} (#{action})") if @dry_run

      duplicate ? link.destroy! : link.update!(name: PEDOMAN_NEW_TITLE)
      navigation_changed! # kunci cache halaman/footer memuat admin_action_taken_at; footer di-cache terpisah
      say "rename_pedoman: tautan ##{link.id} #{link.url} #{action}"
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotDestroyed => e
      @pending -= 1
      say "rename_pedoman: GAGAL tautan ##{link.id}: #{e.message}"
    end

    # UX5: ganti HANYA baris heading level 1 di body_markdown Page code-of-conduct; isi lain tidak berubah.
    # save! merender ulang body_html (processed_html) lewat callback model Page.
    def rename_pedoman_heading
      page = Page.find_by(slug: PEDOMAN_SLUG, subforem_id: nil)
      return say("rename_pedoman_heading: page #{PEDOMAN_SLUG} belum ada, dilewati") unless page

      markdown = page.body_markdown.to_s
      unless markdown.match?(PEDOMAN_HEADING_PATTERN)
        return say("rename_pedoman_heading: page #{PEDOMAN_SLUG} tidak ada perubahan")
      end

      @pending += 1
      old_line = markdown[/#{PEDOMAN_HEADING_PATTERN.source}.*$/, 0].to_s.chomp("\r")
      new_line = old_line.sub(PEDOMAN_HEADING_PATTERN, "# #{PEDOMAN_NEW_TITLE}")
      change = "#{old_line.inspect} menjadi #{new_line.inspect}"
      return say("rename_pedoman_heading: page #{PEDOMAN_SLUG} #{verb_pending} (#{change})") if @dry_run

      page.body_markdown = markdown.sub(PEDOMAN_HEADING_PATTERN, "# #{PEDOMAN_NEW_TITLE}")
      page.save!
      say "rename_pedoman_heading: page #{PEDOMAN_SLUG} heading diganti (#{change})"
    rescue ActiveRecord::RecordInvalid => e
      @pending -= 1
      say "rename_pedoman_heading: GAGAL page #{PEDOMAN_SLUG}: #{e.message}"
    end

    # UX-03c: hapus "Hiburan & Sport" HANYA bila tautan kanonik "Hiburan & Komunitas" (url sama, subforem sama) ada.
    def remove_duplicate_hiburan_nav
      urls = [HIBURAN_URL, URL.url(HIBURAN_URL)]
      links = NavigationLink.where(name: HIBURAN_DUPLICATE_NAME, url: urls).to_a
      return say("remove_duplicate_hiburan_nav: tidak ada perubahan") if links.empty?

      links.each { |link| remove_hiburan_link(link, urls) }
    end

    def remove_hiburan_link(link, urls)
      label = "tautan ##{link.id} #{link.name.inspect} #{link.url}"
      unless NavigationLink.exists?(name: HIBURAN_CANONICAL_NAME, url: urls, subforem_id: link.subforem_id)
        canonical = HIBURAN_CANONICAL_NAME.inspect
        return say("remove_duplicate_hiburan_nav: #{label} dilewati (tautan #{canonical} belum ada)")
      end

      @pending += 1
      return say("remove_duplicate_hiburan_nav: #{label} #{verb_pending} (dihapus, duplikat kanonik)") if @dry_run

      link.destroy!
      navigation_changed!
      say "remove_duplicate_hiburan_nav: #{label} dihapus"
    rescue ActiveRecord::RecordNotDestroyed => e
      @pending -= 1
      say "remove_duplicate_hiburan_nav: GAGAL #{label}: #{e.message}"
    end

    # T-02: tautan footer ke halaman bantuan program, setelah tautan tata kelola (urutan terakhir section other).
    def link_help_pages
      HELP_PAGES.each { |help| link_help_page(help) }
    end

    def update_program_topic_instructions
      slug = Opini::Setup::PROGRAMS_PAGE[:slug]
      page = Page.find_by(slug: slug, subforem_id: nil, is_top_level_path: true)
      unless page && !page.uses_page_template? && page.redirect_to_url.blank? &&
          page.body_markdown.to_s.match?(PROGRAM_TOPIC_OLD_INSTRUCTIONS)
        return say("update_program_topic_instructions: tidak ada perubahan")
      end

      if @dry_run
        @pending += 1
        return say("update_program_topic_instructions: page #{slug} #{verb_pending}")
      end

      changed = page.with_lock do
        next false if page.uses_page_template? || page.redirect_to_url.present?

        body = page.body_markdown.to_s
        next false unless body.match?(PROGRAM_TOPIC_OLD_INSTRUCTIONS)

        updated = body.sub(PROGRAM_TOPIC_OLD_INSTRUCTIONS, PageContent::PROGRAM_TOPIC_WRITE_INSTRUCTIONS)
        page.update!(body_markdown: updated)
      end
      return say("update_program_topic_instructions: tidak ada perubahan") unless changed

      @pending += 1
      say "update_program_topic_instructions: page #{slug} diperbarui"
    rescue ActiveRecord::RecordInvalid => e
      say "update_program_topic_instructions: GAGAL page #{slug}: #{e.message}"
    end

    # Sprint 2C: tautan bantuan kartu memakai halaman Kriteria Kurasi yang sama.
    def explain_article_kinds
      return say("explain_article_kinds: tidak ada perubahan") unless Opini::ArticleKinds.enabled?

      meta = Opini::Setup::CURATION_PAGE
      page = Page.find_or_initialize_by(slug: meta[:slug], subforem_id: nil)
      if page.persisted?
        unless page.is_top_level_path?
          return say("explain_article_kinds: page #{page.slug} bukan halaman tingkat atas, dilewati")
        end

        if page.body_markdown.blank? || page.uses_page_template? || page.redirect_to_url.present?
          return say("explain_article_kinds: page #{page.slug} memakai format khusus, dilewati")
        end
        if page.body_markdown.lines.any? { |line| line.strip == PageContent::ARTICLE_KINDS_HEADING }
          return say("explain_article_kinds: tidak ada perubahan")
        end
      end

      @pending += 1
      return say("explain_article_kinds: page #{page.slug} #{verb_pending} (tambah Jenis tulisan)") if @dry_run

      if page.new_record?
        name = Settings::Community.community_name
        page.assign_attributes(title: meta[:title], description: "#{meta[:title]} #{name}", template: "contained",
                               is_top_level_path: true, body_markdown: PageContent.kriteria_kurasi(name))
      else
        page.body_markdown = "#{page.body_markdown}\n\n#{PageContent.article_kinds_section}\n"
      end
      page.save!
      say "explain_article_kinds: bagian Jenis tulisan ditambahkan ke page #{page.slug}"
    rescue ActiveRecord::RecordInvalid => e
      @pending -= 1
      say "explain_article_kinds: GAGAL page #{page.slug}: #{e.message}"
    end

    def link_help_page(help)
      path = "/#{help[:slug]}"
      page = Page.find_by(slug: help[:slug], subforem_id: nil)
      return say("link_help_pages: page #{help[:slug]} belum ada, dilewati") unless page
      return say("link_help_pages: #{path} tidak ada perubahan") if NavigationLink.exists?(url: [path, URL.url(path)])

      @pending += 1
      return say("link_help_pages: #{path} #{verb_pending} (tautan #{page.title.inspect} ditambahkan)") if @dry_run

      create_help_link(page, path, help[:icon])
      say "link_help_pages: tautan #{page.title.inspect} ke #{path} ditambahkan"
    rescue ActiveRecord::RecordInvalid => e
      @pending -= 1
      say "link_help_pages: GAGAL #{path}: #{e.message}"
    end

    def create_help_link(page, path, icon)
      position = NavigationLink.where(section: :other, subforem_id: nil).maximum(:position).to_i + 1
      svg = Rails.root.join("app/assets/images/twemoji/#{icon}.svg").read.strip
      NavigationLink.create!(name: page.title, url: path, icon: svg, display_to: :all, position: position,
                             section: :other)
      navigation_changed!
    end

    # Footer di-cache Rails.cache "navigation_links" (15 menit) dan kunci halaman memuat admin_action_taken_at.
    def navigation_changed!
      Rails.cache.delete("navigation_links")
      [true, false].product([nil, *Subforem.ids]).each do |signed, subforem_id|
        Rails.cache.delete("navigation_links-#{signed}-#{subforem_id}")
      end
      Settings::General.admin_action_taken_at = Time.current
      EdgeCache::PurgeByKey.call("navigation_links", fallback_paths: "/async_info/navigation_links")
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
