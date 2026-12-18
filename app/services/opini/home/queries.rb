module Opini
  module Home
    # Query beranda editorial. Nilai yang disimpan di Rails.cache hanya ID / tuple kecil.
    module Queries
      TRENDING_TTL = 30.minutes
      TRENDING_WINDOW = 7.days
      TRENDING_MIN = 3
      TRENDING_LIMIT = 10

      # Topik (non-kanal) yang paling banyak dipakai tulisan terbit 7 hari terakhir.
      # Bila kurang dari TRENDING_MIN, dilengkapi tag ber-hotness_score tertinggi.
      # Hasil: [[name, pretty_name], ...] — name untuk URL /t/<name>, pretty_name untuk label.
      def self.trending_tags(limit: TRENDING_LIMIT)
        ids = Rails.cache.fetch(Opini::Home.cache_key("trending-tags", limit), expires_in: TRENDING_TTL) do
          compute_trending_tag_ids(limit)
        end
        by_id = Tag.where(id: ids).pluck(:id, :name, :pretty_name).index_by(&:first)
        ids.filter_map { |id| by_id[id]&.drop(1) }
      end

      HERO_TTL = 5.minutes
      FEED_TTL = 90.seconds
      HERO_CANDIDATES = 10
      HERO_PICKS = 4

      # Sorotan utama: { headline: id, picks: [id, ...], fallback: bool }.
      # Headline = featured terbaru yang punya gambar (bila tak ada, featured terbaru);
      # picks = featured berikutnya. Tanpa featured: artikel terpopuler pekan ini
      # (fallback: true). Tanpa artikel sama sekali: {}.
      # Hasil cukup di-cache oleh fragment hero agar TTL lima menit tidak bertumpuk.
      def self.hero_ids
        curated = curated_hero_ids # Fork Opini Portal (F8): Artikel Utama aktif menggantikan pemilihan hero
        return curated if curated

        rows = base.featured.order(published_at: :desc, id: :desc).limit(HERO_CANDIDATES)
          .pluck(:id, Arel.sql("articles.main_image IS NOT NULL AND articles.main_image <> ''"))
        if rows.any?
          headline = (rows.detect(&:last) || rows.first).first
          picks = rows.map(&:first) - [headline]
          return { headline: headline, picks: picks.first(HERO_PICKS), fallback: false }
        end

        ids = weekly_popular_scope(limit: HERO_PICKS + 1).ids
        return {} if ids.empty?

        { headline: ids.first, picks: ids.drop(1), fallback: true }
      end

      # F8: headline = Artikel Utama aktif terbaru (headline_at); picks = Utama lain, lalu Pilihan terbaru
      # sebagai pelengkap. nil bila flag mati atau belum ada Utama (=> perilaku hero F2).
      def self.curated_hero_ids
        return unless Opini::Curation.enabled?

        Opini::Curation.clear_stale_headlines!
        headlines = Opini::Curation.headline_ids
        return if headlines.empty?

        picks = headlines.drop(1)
        if picks.size < HERO_PICKS
          filler = base.featured.where.not(id: headlines).order(published_at: :desc, id: :desc)
            .limit(HERO_PICKS - picks.size).ids
          picks += filler
        end
        { headline: headlines.first, picks: picks.first(HERO_PICKS), fallback: false, curated: true }
      end

      # F8: tulisan Diangkat Kembali aktif (maks RESURFACE_DISPLAY), terbaru diangkat dulu. [] bila flag mati.
      def self.resurfaced_ids
        return [] unless Opini::Curation.enabled?

        Opini::Curation.resurfaced_ids
      end

      # Feed bertab: { ids: [id, ...], has_next: bool } — PER_PAGE + 1 ID diambil agar
      # has_next diketahui tanpa COUNT.
      # Fork Opini Portal (UX3, UX-04a): halaman 1 tab Terbaru/Terpopuler tidak mengulang artikel hero dan
      # Diangkat Kembali. Pengurangan dilakukan SETELAH hasil cache diambil dan tidak menggeser offset halaman
      # 2 dst (tanpa celah). Bila semua ID habis terkurangi (situs kecil), daftar asli dipakai agar tidak kosong.
      def self.feed_ids(filter:, page: 1)
        filter = Opini::Home.normalize_filter(filter)
        page = Opini::Home.normalize_page(page)
        feed = Rails.cache.fetch(Opini::Home.cache_key("feed", filter, page), expires_in: FEED_TTL) do
          ids = feed_scope(filter, page).ids
          { ids: ids.first(Opini::Home::PER_PAGE), has_next: ids.size > Opini::Home::PER_PAGE }
        end
        return feed unless page == 1 && filter != "pilihan"

        remaining = feed[:ids] - displayed_ids.values.flatten
        remaining.empty? ? feed : feed.merge(ids: remaining)
      end

      # Fork Opini Portal (UX3, UX-04a): ID modul atas beranda yang sudah tampil (ID kecil di Rails.cache):
      # { hero: [headline, *picks], resurfaced: [...] }. Kunci memuat token kurasi supaya ikut ter-bust.
      def self.displayed_ids
        Rails.cache.fetch(Opini::Home.cache_key("displayed-ids", Opini::Curation.cache_token),
                          expires_in: HERO_TTL) do
          hero = hero_ids
          { hero: [hero[:headline], *hero[:picks]].compact, resurfaced: resurfaced_ids }
        end
      end

      # Fork Opini Portal (UX3, UX-03b): ada artikel Pilihan (featured)? Query murah ber-cache singkat
      # (HERO_TTL, kunci ikut token kurasi); tab Pilihan hanya tampil bila true.
      def self.featured_any?
        Rails.cache.fetch(Opini::Home.cache_key("featured-any", Opini::Curation.cache_token),
                          expires_in: HERO_TTL) do
          base.featured.exists?
        end
      end

      CHANNEL_TTL = 5.minutes
      OTHER_CHANNELS_LIMIT = 4

      # Fork Opini Portal (UX3, UX-03a): kanal (tag) belum punya tulisan terbit? Cache 5 menit.
      def self.channel_empty?(tag)
        has = Rails.cache.fetch(Opini::Home.cache_key("channel-has-articles", tag.id), expires_in: CHANNEL_TTL) do
          tag.articles.published.from_subforem.exists?
        end
        !has
      end

      # Kanal resmi lain yang punya tulisan (30 hari terakhir), maks `limit`: [[name, pretty_name], ...].
      def self.other_channels(except:, limit: OTHER_CHANNELS_LIMIT)
        channel_activity.reject { |name, _, _, month| name == except.to_s || month.to_i.zero? }
          .first(limit).map { |name, pretty, _, _| [name, pretty] }
      end

      SIDEBAR_TTL = 10.minutes
      SIDEBAR_STATS_TTL = 30.minutes
      POPULAR_LIMIT = 7
      AUTHORS_LIMIT = 5
      AUTHORS_WINDOW = 30.days

      def self.ranking_widgets_visible?
        minimum = Settings::Opini.ranking_widgets_min_articles
        count = Rails.cache.fetch(Opini::Home.cache_key("published-count"), expires_in: FEED_TTL) do
          Article.published.from_subforem.count
        end
        count >= minimum
      end

      # Tulisan terpopuler 7 hari terakhir (urut skor): [id, ...].
      # UX-04a: ID hero dibuang; diambil limit + jumlah hero lalu dipotong ke limit.
      def self.popular_week_ids(limit: POPULAR_LIMIT)
        hero = displayed_ids[:hero]
        fetch_limit = limit + hero.size
        ids = Rails.cache.fetch(Opini::Home.cache_key("popular-week", fetch_limit), expires_in: SIDEBAR_TTL) do
          weekly_popular_scope(limit: fetch_limit).ids
        end
        (ids - hero).first(limit)
      end

      SECTION_TTL = 5.minutes
      CHANNEL_BLOCK_LIMIT = 5
      POPULAR_GRID_LIMIT = 6
      POPULAR_GRID_MIN = 3
      PICKS_LIMIT = 6
      PICKS_CANDIDATES = 60
      TOPICS_LIMIT = 12

      # Fork Opini Portal (OD-19): ID tulisan satu blok kanal/Liputan Khusus: terbaru dengan tag `slug`,
      # tanpa ID yang sudah tampil di hero/Diangkat Kembali. Hanya ID kecil di Rails.cache.
      def self.channel_block_ids(slug, limit: CHANNEL_BLOCK_LIMIT)
        shown = displayed_ids.values.flatten
        ids = Rails.cache.fetch(Opini::Home.cache_key("channel-block", slug, limit + shown.size),
                                expires_in: SECTION_TTL) do
          base.cached_tagged_with(slug).order(published_at: :desc, id: :desc).limit(limit + shown.size).ids
        end
        (ids - shown).first(limit)
      end

      # Fork Opini Portal (OD-19): 6 tulisan terpopuler untuk grid Konten Populer. 7 hari; bila kurang dari
      # POPULAR_GRID_MIN dilengkapi 30 hari berskor tertinggi.
      def self.popular_grid_ids(limit: POPULAR_GRID_LIMIT)
        Rails.cache.fetch(Opini::Home.cache_key("popular-grid", limit), expires_in: SECTION_TTL) do
          ids = weekly_popular_scope(limit: limit).ids
          if ids.size < POPULAR_GRID_MIN
            month = Articles::Feeds::Timeframe.call("month", number_of_articles: limit * 2)
              .reorder(score: :desc, published_at: :desc, id: :desc).ids
            ids = (ids + month).uniq.first(limit)
          end
          ids
        end
      end

      # Fork Opini Portal (OD-19): Artikel Pilihan lintas kanal: featured terbaru per kanal resmi (satu per kanal),
      # maks PICKS_LIMIT, terbaru dulu, tanpa tulisan hero. Tidak ada featured => [].
      def self.picks_ids(limit: PICKS_LIMIT)
        shown = displayed_ids.values.flatten
        rows = Rails.cache.fetch(Opini::Home.cache_key("picks", limit + shown.size, Opini::Curation.cache_token),
                                 expires_in: SECTION_TTL) do
          candidates = base.featured.where.not(id: shown).order(published_at: :desc, id: :desc)
            .limit(PICKS_CANDIDATES).pluck(:id, :cached_tag_list)
          seen = []
          candidates.filter_map do |id, tag_list|
            slug = (Opini::Channels.slugs & tag_list.to_s.split(/\s*,\s*/)).first
            next if slug.nil? || seen.include?(slug)

            seen << slug
            id
          end.first(limit)
        end
        rows - shown
      end

      # Fork Opini Portal (OD-19): tag kurasi (story/liputan/topik) sesuai urutan `slugs`; tag yang tidak ada dilewati.
      def self.tags_by_slugs(slugs)
        slugs = Array(slugs)
        return [] if slugs.empty?

        by_name = Tag.where(name: slugs).index_by(&:name)
        slugs.filter_map { |slug| by_name[slug] }
      end

      # Fork Opini Portal (OD-19): tag untuk "Simak Topik Pilihan": topic_tags, atau fallback tag `supported`
      # bukan kanal resmi menurut hotness_score.
      def self.topic_tags(slugs: Settings::Opini.topic_tags, limit: TOPICS_LIMIT)
        configured = tags_by_slugs(slugs)
        return configured.first(limit) if configured.any?

        Tag.supported.where.not(id: Opini::Channels.tag_ids)
          .order(hotness_score: :desc, id: :asc).limit(limit).to_a
      end

      POLL_TTL = 10.minutes

      # Fork Opini Portal (OD-19 Fase 2): [article_id, poll_id] poll pilihan (single/multiple choice, >= 2 opsi)
      # milik tulisan terbit terbaru; nil bila tidak ada. Poll survei (tanpa article) dan scale/text_input diabaikan.
      # Hanya tuple kecil di Rails.cache.
      def self.poll_article_id
        row = Rails.cache.fetch(Opini::Home.cache_key("poll-article"), expires_in: POLL_TTL) do
          Poll.where(type_of: %i[single_choice multiple_choice])
            .where("(SELECT COUNT(*) FROM poll_options WHERE poll_options.poll_id = polls.id) >= 2")
            .joins(:article).merge(base)
            .order("articles.published_at DESC, polls.id DESC").pick("articles.id", "polls.id") || []
        end
        row.presence
      end

      SURVEY_TTL = 1.minute

      # Fork Opini Portal (OD-22): ID Survey aktif terbaru (Admin > Kelola Survei) untuk section "Ikuti Polling Ini";
      # nil bila tidak ada. Syarat: active, slug terisi (URL /survey/:slug), minimal satu poll. "Terbaru" =
      # created_at menurun, lalu id menurun (deterministik; mengedit survei lama tidak memindahkannya ke atas).
      # Hanya satu integer di Rails.cache. TTL pendek (1 menit) karena fragment _poll masih menambah SECTION_TTL,
      # sehingga perubahan admin terlihat paling lama sekitar 6 menit. false disimpan sebagai penanda "tidak ada".
      def self.active_survey_id
        id = Rails.cache.fetch(Opini::Home.cache_key("active-survey"), expires_in: SURVEY_TTL) do
          Survey.where(active: true).where.not(slug: [nil, ""])
            .where("EXISTS (SELECT 1 FROM polls WHERE polls.survey_id = surveys.id)")
            .order(created_at: :desc, id: :desc).pick(:id) || false
        end
        id || nil
      end

      SIDE_FALLBACK_LIMIT = 4

      # Fork Opini Portal (OD-18): isi cadangan kolom kanan hero saat tidak ada picks.
      # { ids: [...], kind: :popular | :latest }; ID hero dibuang. Hanya ID kecil di Rails.cache.
      def self.hero_side_fallback(limit: SIDE_FALLBACK_LIMIT)
        popular = popular_week_ids(limit: limit)
        return { ids: popular, kind: :popular } if popular.any?

        hero = displayed_ids[:hero]
        ids = Rails.cache.fetch(Opini::Home.cache_key("side-latest", limit + hero.size), expires_in: SIDEBAR_TTL) do
          base.order(published_at: :desc, id: :desc).limit(limit + hero.size).ids
        end
        { ids: (ids - hero).first(limit), kind: :latest }
      end

      # Jumlah tulisan terbit per kanal resmi: [[name, pretty_name, count_7d, count_30d], ...],
      # urut menurut aktivitas 7 hari (lalu 30 hari, lalu urutan kanal resmi). Kanal tanpa tulisan tetap muncul.
      def self.channel_activity
        rows = Rails.cache.fetch(Opini::Home.cache_key("channel-activity"), expires_in: SIDEBAR_STATS_TTL) do
          compute_channel_activity
        end
        tags = Opini::Channels.tags.index_by(&:id)
        rows.filter_map do |tag_id, week, month|
          tag = tags[tag_id]
          [tag.name, tag.pretty_name.presence || tag.name, week, month] if tag
        end
      end

      # Penulis dengan tulisan terbit terbanyak 30 hari terakhir (bukan spam/suspended):
      # [{ user: User, count: Integer, article: Article }, ...] — article = tulisan terbarunya.
      def self.active_authors(limit: AUTHORS_LIMIT)
        rows = Rails.cache.fetch(Opini::Home.cache_key("active-authors", limit), expires_in: SIDEBAR_STATS_TTL) do
          compute_active_authors(limit)
        end
        users = User.where(id: rows.map(&:first)).includes(:roles).index_by(&:id)
        articles = Article.where(id: rows.map(&:last)).select(:id, :title, :path, :slug, :user_id).index_by(&:id)
        rows.filter_map do |user_id, count, article_id|
          user = users[user_id]
          article = articles[article_id]
          { user: user, count: count, article: article } if user && article && !user.spam_or_suspended?
        end.first(limit)
      end

      def self.compute_channel_activity
        channel_ids = Opini::Channels.tag_ids
        week = channel_counts(channel_ids, 7.days)
        month = channel_counts(channel_ids, 30.days)
        rows = channel_ids.each_with_index.map { |id, i| [id, week.fetch(id, 0), month.fetch(id, 0), i] }
        rows.sort_by { |_, w, m, i| [-w, -m, i] }.map { |id, w, m, _| [id, w, m] }
      end

      def self.channel_counts(channel_ids, window)
        return {} if channel_ids.empty?

        ActsAsTaggableOn::Tagging
          .joins("INNER JOIN articles ON articles.id = taggings.taggable_id")
          .where(taggable_type: "Article", context: "tags", tag_id: channel_ids)
          .merge(base.where(published_at: window.ago..))
          .group(:tag_id).count
      end

      # Ambil kandidat lebih banyak dari `limit` karena penulis spam/suspended dibuang saat render.
      def self.compute_active_authors(limit)
        window = base.where(published_at: AUTHORS_WINDOW.ago..)
        counts = window.group(:user_id).order(Arel.sql("COUNT(*) DESC, articles.user_id")).limit(limit * 2).count
        return [] if counts.empty?

        latest = window.where(user_id: counts.keys)
          .order(:user_id, published_at: :desc, id: :desc)
          .pluck(Arel.sql("DISTINCT ON (articles.user_id) articles.user_id"), :id).to_h
        counts.filter_map { |user_id, count| [user_id, count, latest[user_id]] if latest[user_id] }
      end

      # Offset query, satu halaman + 1 baris. ID memecahkan seri di setiap tab.
      def self.feed_scope(filter, page)
        per = Opini::Home::PER_PAGE
        scope =
          case filter
          when "terpopuler"
            weekly_popular_scope(limit: per, page: page)
          when "pilihan"
            base.featured.order(published_at: :desc, id: :desc).page(page).per(per)
          else
            # Sprint 1A: Latest bawaan memakai "score > N", sehingga ambang 0 (situs baru) menyaring semua tulisan
            # score 0. Ambang admin di sini bermakna "score >= N" (0 = tidak menyaring): Latest dipanggil dengan
            # batas bawah bawaannya, lalu ambang admin diterapkan sebagai >=.
            Articles::Feeds::Latest.call(page: page, number_of_articles: per)
              .where("articles.score >= ?", Settings::UserExperience.home_feed_minimum_score)
              .where("articles.score >= ?", Settings::UserExperience.index_minimum_score)
              .reorder(published_at: :desc, id: :desc)
          end
        scope.limit(per + 1).offset((page - 1) * per)
      end

      def self.weekly_popular_scope(limit:, page: 1)
        Articles::Feeds::Timeframe.call("week", page: page, number_of_articles: limit)
          .reorder(score: :desc, published_at: :desc, id: :desc)
      end

      def self.base
        Article.published.from_subforem.where("articles.score > ?", Articles::Feeds::Latest::MINIMUM_SCORE)
      end

      def self.compute_trending_tag_ids(limit)
        channel_ids = Opini::Channels.tag_ids
        counts = ActsAsTaggableOn::Tagging
          .joins("INNER JOIN articles ON articles.id = taggings.taggable_id")
          .where(taggable_type: "Article", context: "tags")
          .merge(base.where(published_at: TRENDING_WINDOW.ago..))
          .where.not(tag_id: channel_ids)
          .group(:tag_id).order(Arel.sql("COUNT(*) DESC, taggings.tag_id")).limit(limit).count
        ids = counts.keys
        return ids if ids.size >= TRENDING_MIN

        filler = Tag.from_subforem.where.not(id: channel_ids + ids).where("taggings_count > 0")
          .order(hotness_score: :desc, id: :asc).limit(limit - ids.size).ids
        ids + filler
      end
      private_class_method :base, :curated_hero_ids, :compute_trending_tag_ids, :feed_scope, :weekly_popular_scope,
                           :compute_channel_activity, :channel_counts, :compute_active_authors
    end
  end
end
