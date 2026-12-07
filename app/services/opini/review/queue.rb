module Opini
  module Review
    # Fork Opini Portal (F7b): kueri layar peninjau (/mod/tinjauan).
    #
    # Cakupan: admin/super_moderator melihat semua kanal (termasuk "tanpa kanal"); moderator kanal hanya
    # artikel yang memuat salah satu kanal resminya (sama dengan Opini::Review.can_review?, yang membaca
    # tag artikel, bukan kolom `channel` yang hanya menyimpan kanal pertama).
    module Queue
      PER_PAGE = 50
      NO_CHANNEL = "-".freeze
      TABS = { "menunggu" => "menunggu_tinjauan", "revisi" => "perlu_revisi", "ditolak" => "ditolak" }.freeze
      DEFAULT_TAB = "menunggu".freeze
      HISTORY_TAB = "riwayat".freeze
      HISTORY_KINDS = %w[perlu_revisi ditolak disetujui dikembalikan_ke_draf ditarik laporan_ditinjau].freeze
      WARN_AFTER = 24.hours

      module_function

      def tab(value)
        tabs.include?(value.to_s) ? value.to_s : DEFAULT_TAB
      end

      def tabs
        [*TABS.keys, Reported::TAB, HISTORY_TAB]
      end

      # Slug kanal yang boleh dilihat peninjau, atau nil bila boleh semuanya (staf).
      def channel_slugs(viewer)
        return if Opini::Review.staff?(viewer)

        Opini::Channels.slugs & viewer.moderator_for_tags_not_cached
      end

      # Pilihan filter kanal: staf mendapat semua kanal + "tanpa kanal".
      def channel_options(viewer)
        slugs = channel_slugs(viewer)
        return slugs.map { |slug| [slug, slug] } if slugs

        Opini::Channels.slugs.map { |slug| [slug, slug] } + [[nil, NO_CHANNEL]]
      end

      # @return [Hash] { reviews: Array<Opini::ArticleReview>, next_page: Integer|nil }
      def page(viewer, tab:, channel: nil, page: 1)
        page = [page.to_i, 1].max
        relation = scoped_reviews(viewer, channel).where(state: TABS.fetch(tab))
        order = tab == DEFAULT_TAB ? { submitted_at: :asc, id: :asc } : { reviewed_at: :desc, id: :desc }
        rows = relation.includes(:article, :author).order(order).offset((page - 1) * PER_PAGE).limit(PER_PAGE + 1).to_a
        reviews = rows.first(PER_PAGE)
        { reviews: reviews, next_page: (page + 1 if rows.size > PER_PAGE), author_stats: author_stats(reviews) }
      end

      # 50 event keputusan terbaru (tanpa paginasi).
      def history(viewer, channel: nil)
        relation = Opini::ArticleReviewEvent.where(kind: HISTORY_KINDS).joins(:article)
        relation = apply_channel(relation, viewer, channel, article_table: "articles")
        relation.includes(:actor, article: %i[user opini_review])
          .order(created_at: :desc, id: :desc).limit(PER_PAGE).to_a
      end

      def counts(viewer, channel: nil)
        grouped = scoped_reviews(viewer, channel).where(state: TABS.values).group(:state).count
        TABS.transform_values { |state| grouped.fetch(state, 0) }
      end

      def pending_count(viewer)
        pending(viewer).count
      end

      def pending(viewer)
        scoped_reviews(viewer, nil).pending
      end

      def scoped_reviews(viewer, channel)
        apply_channel(Opini::ArticleReview.joins(:article), viewer, channel, article_table: "articles")
      end

      # Staf: filter opsional (slug atau NO_CHANNEL). Moderator: irisan kanal resminya dengan filter.
      def apply_channel(relation, viewer, channel, article_table:)
        # Ikuti batas detail, termasuk bila penulis baru menjadi peninjau setelah mengajukan tulisan.
        relation = relation.where.not(article_table => { user_id: viewer.id })
          .where("NOT COALESCE(? = ANY(#{article_table}.co_author_ids), FALSE)", viewer.id)
        allowed = channel_slugs(viewer)
        chosen = channel.presence
        if allowed
          slugs = chosen && allowed.include?(chosen) ? [chosen] : allowed
          return relation.none if slugs.empty?

          matching_tags(relation, slugs, article_table)
        elsif chosen == NO_CHANNEL
          no_channel(relation, article_table)
        elsif chosen && Opini::Channels.slugs.include?(chosen)
          matching_tags(relation, [chosen], article_table)
        else
          relation
        end
      end

      # `cached_tag_list` berformat "a, b, c"; slug berasal dari konstanta Opini::Setup::CHANNELS.
      def matching_tags(relation, slugs, article_table)
        relation.where("#{article_table}.cached_tag_list ~ ?", tag_pattern(slugs))
      end

      def no_channel(relation, article_table)
        relation.where("#{article_table}.cached_tag_list IS NULL OR #{article_table}.cached_tag_list !~ ?",
                       tag_pattern(Opini::Channels.slugs))
      end

      def tag_pattern(slugs)
        "(^|,[[:space:]]*)(#{slugs.map { |slug| Regexp.escape(slug) }.join('|')})([[:space:]]*,|$)"
      end

      # { author_id => { approved:, trusted: } } dalam dua kueri untuk satu halaman.
      def author_stats(reviews)
        ids = reviews.map(&:author_id).uniq
        approved = Opini::ArticleReview.where(author_id: ids, state: "disetujui").group(:author_id).count
        trusted = Role.joins("INNER JOIN users_roles ON users_roles.role_id = roles.id")
          .where(name: TRUST_ROLE.to_s, users_roles: { user_id: ids }).pluck("users_roles.user_id").to_set
        ids.index_with { |id| { approved: approved.fetch(id, 0), trusted: trusted.include?(id) } }
      end

      # :late (> SLA), :warn (> 24 jam), atau nil.
      def age_level(submitted_at)
        age = Time.current - submitted_at
        return :late if age > SLA
        return :warn if age > WARN_AFTER

        nil
      end
    end
  end
end
