module Opini
  class UiuxFixes
    # Fork Opini Portal (UX6, T-01): URL gambar `http://<domain>/...` yang TERSIMPAN di database (dibuat sebelum situs
    # memakai HTTPS) diseragamkan ke `https://<domain>/...`. Penyebabnya data, bukan ENV: APP_PROTOCOL sudah https.
    # Hanya prefiks domain sendiri yang diganti (domain lain tidak disentuh), dan hanya bila APP_PROTOCOL == "https://".
    # Tidak mengganti gambar atau logo, hanya skema URL. Dipakai sebagai bagian dari STEPS di Opini::UiuxFixes
    # (memakai @pending, @dry_run, say, verb_pending, dan save_without_touching_dates dari kelas induk).
    module HttpsAssets
      HTTPS_PROTOCOL = "https://".freeze
      # Kolom artikel berisi satu URL (string biasa) dan kolom serialisasi YAML (cached_user memuat profile_image_url).
      ARTICLE_URL_COLUMNS = %w[main_image social_image video_thumbnail_url].freeze
      ARTICLE_YAML_COLUMNS = %w[cached_user cached_organization].freeze
      LOGO_FETCH_TIMEOUT = 5

      private

      def https_asset_urls
        unless ApplicationConfig["APP_PROTOCOL"].to_s == HTTPS_PROTOCOL
          return say("https_asset_urls: APP_PROTOCOL bukan #{HTTPS_PROTOCOL}, dilewati")
        end

        domain = Settings::General.app_domain.to_s.strip
        return say("https_asset_urls: app_domain kosong, dilewati") if domain.blank?

        @http_prefix = "http://#{domain}/"
        @https_prefix = "#{HTTPS_PROTOCOL}#{domain}/"
        @https_article_ids = []
        @https_saved_ids = []
        before = @pending
        https_article_columns
        https_article_bodies
        https_settings_values
        https_user_images
        https_profile_data
        https_organization_social_images
        bust_https_caches! if @pending > before && !@dry_run
      end

      def http_like
        "%#{ActiveRecord::Base.sanitize_sql_like(@http_prefix)}%"
      end

      def https_article_columns
        columns = (ARTICLE_URL_COLUMNS + ARTICLE_YAML_COLUMNS).select { |name| Article.column_names.include?(name) }
        columns.each { |name| https_article_column(name) }
      end

      # Penggantian teks di SQL (kolom hanya dari konstanta di atas). cached_user/cached_organization adalah YAML
      # berisi URL polos, jadi mengganti skema tidak merusak serialisasi; update_all melewati callback
      # (tanpa efek samping). updated_at dinaikkan supaya kunci cache fragmen yang memuat artikel ikut berganti.
      def https_article_column(name)
        scope = Article.where("articles.#{name} LIKE ?", http_like)
        ids = scope.ids
        return say("https_asset_urls: articles.#{name} tidak ada perubahan") if ids.empty?

        @pending += ids.size
        return say("https_asset_urls: articles.#{name} #{verb_pending} (#{ids.size} baris)") if @dry_run

        sql = "#{name} = replace(#{name}, ?, ?), updated_at = ?"
        scope.update_all([sql, @http_prefix, @https_prefix, Time.current])
        @https_article_ids |= ids
        say "https_asset_urls: articles.#{name} diperbarui (#{ids.size} baris)"
      end

      # body_markdown: ganti di markdown lalu simpan lewat model (save! merender ulang processed_html). Hanya artikel
      # yang body_markdown-nya memuat http yang dipilih (bukan processed_html) supaya langkah ini idempoten.
      # Tanggal terbit/edit dipulihkan; save! sendiri sudah mem-bust cache artikel.
      def https_article_bodies
        scope = Article.where("articles.body_markdown LIKE ?", http_like)
        total = scope.count
        return say("https_asset_urls: articles.body_markdown tidak ada perubahan") if total.zero?

        @pending += total
        if @dry_run
          return say("https_asset_urls: articles.body_markdown #{verb_pending} (#{total} artikel: " \
                     "#{scope.ids.join(', ')})")
        end

        done = 0
        scope.find_each { |article| done += 1 if https_article_body(article) }
        say "https_asset_urls: articles.body_markdown dirender ulang (#{done} dari #{total} artikel)"
      end

      def https_article_body(article)
        text = article.body_markdown.to_s.gsub(@http_prefix, @https_prefix)
        return mark_https_article(article.id) if save_without_touching_dates(article, text)

        failed_https_article(article, "judul/tag/status akan berubah (front matter lama di body); dibatalkan")
      rescue ActiveRecord::RecordInvalid => e
        failed_https_article(article, e.message)
      end

      def mark_https_article(article_id)
        @https_saved_ids |= [article_id] # sudah di-bust oleh save! (after_save :bust_cache)
        true
      end

      def failed_https_article(article, reason)
        @pending -= 1
        say "https_asset_urls: GAGAL artikel ##{article.id}: #{reason}"
        false
      end

      # Settings::General: semua nilai string yang memuat URL domain sendiri (logo, resized_logo, original_logo,
      # main_social_image, mascot, favicon, dst). Nilai non-string dan URL domain lain tidak disentuh. Tidak lewat
      # setter (resized_logo= menghitung ulang rasio), jadi hanya skema URL yang berubah.
      def https_settings_values
        records = Settings::General.where("value LIKE ?", http_like).to_a.select { |record| record.value.is_a?(String) }
        return say("https_asset_urls: Settings::General tidak ada perubahan") if records.empty?

        records.each { |record| https_setting(record) }
      end

      def https_setting(record)
        label = "Settings::General.#{record.var}#{" (subforem #{record.subforem_id})" if record.subforem_id}"
        @pending += 1
        return say("https_asset_urls: #{label} #{verb_pending}") if @dry_run

        record.update!(value: record.value.gsub(@http_prefix, @https_prefix))
        say "https_asset_urls: #{label} diperbarui"
      rescue ActiveRecord::RecordInvalid => e
        @pending -= 1
        say "https_asset_urls: GAGAL #{label}: #{e.message}"
      end

      # Kolom profile_image pengguna biasanya hanya nama berkas; bila ada yang menyimpan URL penuh, ganti skemanya.
      def https_user_images
        scope = User.where("users.profile_image LIKE ?", http_like)
        count = scope.count
        return say("https_asset_urls: users.profile_image tidak ada perubahan") if count.zero?

        @pending += count
        return say("https_asset_urls: users.profile_image #{verb_pending} (#{count} baris)") if @dry_run

        scope.update_all(["profile_image = replace(profile_image, ?, ?)", @http_prefix, @https_prefix])
        say "https_asset_urls: users.profile_image diperbarui (#{count} baris)"
      end

      # Fork Opini Portal (deploy UX4-UX6): og:image profil penulis tersimpan di profiles.data (store_accessor
      # :social_image) dengan skema http; langkah UX6 tidak mencakupnya. update_all melewati callback (tanpa
      # regenerasi gambar sosial). JSON tidak rusak karena hanya skema URL domain sendiri yang diganti.
      def https_profile_data
        scope = Profile.where("profiles.data::text LIKE ?", http_like)
        count = scope.count
        return say("https_asset_urls: profiles.data (social_image) tidak ada perubahan") if count.zero?

        @pending += count
        return say("https_asset_urls: profiles.data (social_image) #{verb_pending} (#{count} baris)") if @dry_run

        scope.update_all(["data = replace(data::text, ?, ?)::jsonb, updated_at = ?", @http_prefix, @https_prefix,
                          Time.current])
        say "https_asset_urls: profiles.data (social_image) diperbarui (#{count} baris)"
      end

      # og:image organisasi tersimpan di organizations.social_image dengan skema http.
      def https_organization_social_images
        scope = Organization.where("organizations.social_image LIKE ?", http_like)
        count = scope.count
        return say("https_asset_urls: organizations.social_image tidak ada perubahan") if count.zero?

        @pending += count
        return say("https_asset_urls: organizations.social_image #{verb_pending} (#{count} baris)") if @dry_run

        scope.update_all(["social_image = replace(social_image, ?, ?)", @http_prefix, @https_prefix])
        say "https_asset_urls: organizations.social_image diperbarui (#{count} baris)"
      end

      # Edge dan fragment cache memuat URL lama: bust tiap artikel yang berubah + naikkan admin_action_taken_at
      # (bagian kunci cache halaman/footer, pola yang sama dengan navigation_changed!). Cache Settings dibersihkan
      # otomatis oleh after_commit model, dan cache ID beranda (Opini::Home) hanya menyimpan ID sehingga aman.
      def bust_https_caches!
        # Artikel yang disimpan lewat model sudah di-bust oleh save!; hanya sisanya (update_all) di-bust di sini.
        ids = @https_article_ids - @https_saved_ids
        Article.where(id: ids).find_each { |article| EdgeCache::BustArticle.call(article) }
        Settings::General.clear_cache
        Settings::General.admin_action_taken_at = Time.current
        say "https_asset_urls: cache dibersihkan (#{ids.size} artikel di-bust, cache halaman)"
      end

      # Logo header tanpa rasio tersimpan (resized_logo_aspect_ratio kosong, mis. FastImage gagal saat unggah lewat
      # http) tidak punya width/height sehingga berisiko CLS. Hitung ulang dari logo yang ada (hanya mengisi rasio).
      def logo_aspect_ratio
        logo = Settings::General.resized_logo.to_s
        return say("logo_aspect_ratio: tidak ada logo, dilewati") if logo.blank?
        return say("logo_aspect_ratio: tidak ada perubahan") if Settings::General.resized_logo_aspect_ratio.present?

        if @dry_run
          @pending += 1
          return say("logo_aspect_ratio: #{verb_pending} (rasio logo dihitung dari #{logo})")
        end

        width, height = SafeFastImage.size(logo, timeout: LOGO_FETCH_TIMEOUT)
        return say("logo_aspect_ratio: ukuran logo tidak terbaca, dilewati") unless width && height

        @pending += 1
        Settings::General.set_resized_logo_aspect_ratio("#{width} / #{height}")
        say "logo_aspect_ratio: rasio logo diisi (#{width} / #{height})"
      end
    end
  end
end
