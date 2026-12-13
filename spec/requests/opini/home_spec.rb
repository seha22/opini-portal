require "rails_helper"

RSpec.describe "Opini home" do
  def enable_opini_home(enabled: true)
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(enabled)
  end

  context "when the opini_home flag is off" do
    before { enable_opini_home(enabled: false) }

    it "renders the stock Forem home" do
      get root_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('id="index-container"')
      expect(response.body).not_to include("opini-home")
    end
  end

  context "when the opini_home flag is on" do
    before { enable_opini_home }

    it "renders the skeleton for signed-out visitors with the configured community name" do
      allow(Settings::Community).to receive(:community_name).and_return("Portal Uji")
      get root_path
      expect(response).to have_http_status(:ok)
      doc = Nokogiri::HTML(response.body)
      expect(doc.at_css("main#main-content.opini-home")).to be_present
      expect(doc.at_css("h1.screen-reader-only").text).to include("Portal Uji")
      expect(response.body).not_to include('id="index-container"')
      expect(response.body).not_to include("Opini Portal")
    end

    it "renders the three filter tabs with the active one marked" do
      create(:article, :past, past_published_at: 1.day.ago, score: 5).update_columns(featured: true)
      get root_path, params: { filter: "pilihan" }
      doc = Nokogiri::HTML(response.body)
      tabs = doc.css(".opini-feed-tabs a")
      expect(tabs.size).to eq(3)
      expect(doc.css('.opini-feed-tabs a[aria-current="page"]').pluck("href")).to eq(["/?filter=pilihan#tulisan"])
    end

    it "falls back to the default tab on an unknown filter and non-scalar page" do
      get "/?filter=xyz&page[]=2"
      expect(response).to have_http_status(:ok)
      doc = Nokogiri::HTML(response.body)
      expect(doc.css('.opini-feed-tabs a[aria-current="page"]').pluck("href")).to eq(["/#tulisan"])
    end

    it "sets the opini surrogate keys" do
      get root_path
      expect(response.headers["Surrogate-Key"].split).to include("main_app_home_page", "opini-home",
                                                                 "opini-channel-bar")
    end

    it "renders for signed-in users without the feed preloads" do
      sign_in create(:user)
      get root_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("opini-home")
      expect(response.body).not_to include('href="/stories/feed')
      expect(response.body).not_to include('href="/sidebars/home"')
    end

    it "keeps the stock feed preloads on the stock home for signed-in users" do
      enable_opini_home(enabled: false)
      sign_in create(:user)
      get root_path
      expect(response.body).to include('href="/sidebars/home"')
    end

    it "renders tab labels from i18n in the active locale" do
      create(:article, :past, past_published_at: 1.day.ago, score: 5).update_columns(featured: true)
      get root_path
      labels = Nokogiri::HTML(response.body).css(".opini-feed-tabs a").map { |a| a.text.strip }
      expect(labels).to eq(%w[terbaru terpopuler pilihan].map { |k| I18n.t("views.opini.feed.tabs.#{k}") })
    end

    context "with the channel bar and trending topics" do
      let(:channel_slugs) { Opini::Setup::CHANNELS.pluck(:slug) }

      before do
        Opini::Setup.call(io: StringIO.new)
        FeatureFlag.disable(:opini_editor) # setup menyalakannya (kanal wajib); spec ini membuat artikel tanpa kanal
        Rails.cache.clear
      end

      it "renders the official channel links and the configured community name" do
        allow(Settings::Community).to receive(:community_name).and_return("Portal Uji")
        get root_path
        doc = Nokogiri::HTML(response.body)
        hrefs = doc.css("#opini-channel-bar a.opini-channel-bar__link").pluck("href")
        expect(hrefs).to eq(["/"] + channel_slugs.map { |slug| "/t/#{slug}" })
        expect(doc.at_css("#opini-channel-bar")["aria-label"]).to eq(I18n.t("views.opini.channel_bar.aria_label"))
        # Sprint 1A: tombol Tulis hanya di header; baris kanal tidak memilikinya (anonim maupun login).
        expect(doc.at_css("#opini-channel-bar a[href='/new']")).to be_nil
        expect(doc.at_css("#opini-channel-bar .opini-channel-bar__write")).to be_nil
        expect(response.body).to include("Portal Uji")
        expect(response.body).not_to include("Opini Portal")
      end

      it "provides a mobile search link only when the visitor lacks the top bar link" do
        get root_path
        doc = Nokogiri::HTML(response.body)
        search = doc.at_css("#opini-channel-bar .opini-channel-bar__search")
        expect(search["href"]).to eq(search_path)
        expect(search["aria-label"]).to eq(I18n.t("views.search.icon.aria_label"))
        expect(doc.at_css("#search-link")).to be_nil

        sign_in create(:user)
        get root_path
        doc = Nokogiri::HTML(response.body)
        expect(doc.at_css("#opini-channel-bar .opini-channel-bar__search")).to be_nil
        expect(doc.at_css("#search-link")).to be_present
      end

      describe "write CTA with fragment caching active" do # rubocop:disable RSpec/NestedGroups
        let(:store) { ActiveSupport::Cache::MemoryStore.new }

        def channel_bar_write_link
          Nokogiri::HTML(response.body).at_css("#opini-channel-bar a[href='/new']")
        end

        before do
          allow(ActionController::Base).to receive_messages(perform_caching: true, cache_store: store)
          allow_any_instance_of(ActionController::Base).to receive_messages(perform_caching: true, cache_store: store) # rubocop:disable RSpec/AnyInstance
        end

        it "never renders a write button in the cached channel bar, for anon or signed-in users" do
          get root_path
          expect(channel_bar_write_link).to be_nil
          sign_in create(:user)
          get root_path
          expect(channel_bar_write_link).to be_nil
          expect(store.instance_variable_get(:@data).keys.grep(/channel-bar/)).not_to be_empty
        end

        it "shows anonymous visitors Forem's registration form at the write target" do
          get "/new"
          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include("article-form")
          expect(response.body).to include("registration")
        end
      end

      it "also renders the channel bar on a channel tag page" do
        get "/t/#{channel_slugs.first}"
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('id="opini-channel-bar"')
      end

      it "does not render the channel bar when the flag is off" do
        enable_opini_home(enabled: false)
        get root_path
        expect(response.body).not_to include("opini-channel-bar")
      end

      it "lists recent non-channel tags as trending topics and leaves channels out" do
        create(:article, :past, tags: "pemilu, #{channel_slugs.first}", past_published_at: 1.day.ago, score: 5)
        get root_path
        trending = Nokogiri::HTML(response.body).css(".opini-trending__link").pluck("href")
        expect(trending).to include("/t/pemilu")
        expect(trending).not_to include("/t/#{channel_slugs.first}")
      end

      it "omits trending topics on page 2" do
        create(:article, :past, tags: "pemilu", past_published_at: 1.day.ago, score: 5)
        get root_path, params: { page: 2 }
        expect(response.body).not_to include("opini-trending")
      end

      it "shows governance pages and channels in the footer" do
        get root_path
        footer_hrefs = Nokogiri::HTML(response.body).css("footer#footer .footer__nav-link a").pluck("href")
        expect(footer_hrefs).to include("/terms", "/privacy", "/about", "/t/#{channel_slugs.first}")
      end
    end

    describe "hero" do
      def featured_article(published_ago:, image: true, **attrs)
        article = create(:article, :past, past_published_at: published_ago, score: 5, **attrs)
        article.update_columns(featured: true, main_image: image ? "https://example.com/hero.jpg" : nil)
        article
      end

      before { Rails.cache.clear }

      it "shows the newest featured article with an image as headline and the others as picks" do
        with_image = featured_article(published_ago: 3.days.ago, title: "Judul Bergambar")
        no_image = featured_article(published_ago: 1.day.ago, image: false, title: "Judul Tanpa Gambar")
        get root_path
        doc = Nokogiri::HTML(response.body)
        image = doc.at_css(".opini-hero .opini-card--large .opini-card__image")
        expect(doc.at_css(".opini-hero .opini-card--large .opini-card__title a").text).to eq(with_image.title)
        expect(doc.at_css(".opini-hero .opini-card--large h2.opini-card__title")).to be_present
        expect(image["src"]).to include("hero.jpg")
        expect(image["fetchpriority"]).to eq("high")
        expect(image["alt"]).to eq(with_image.title) # Sprint 1B: alt gambar kartu/hero = judul
        expect(doc.at_css(".opini-hero__label").text).to eq(I18n.t("views.opini.hero.label_featured"))
        expect(doc.css(".opini-pick__title a").map(&:text)).to eq([no_image.title])
      end

      it "shows the channel badge, byline and summary" do
        slug = Opini::Setup::CHANNELS.first[:slug]
        article = featured_article(published_ago: 1.day.ago, tags: "pemilu, #{slug}")
        article.update_columns(description: "Ringkasan tulisan unggulan")
        get root_path
        doc = Nokogiri::HTML(response.body)
        card = doc.at_css(".opini-hero .opini-card--large")
        expect(card.at_css(".opini-card__badge")["href"]).to eq("/t/#{slug}")
        expect(card.at_css(".opini-card__excerpt").text).to include("Ringkasan tulisan unggulan")
        expect(card.at_css(".opini-card__author").text).to include(article.user.name)
      end

      it "renders no hero (and no error) without any article" do
        get root_path
        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("opini-hero")
      end

      it "falls back to this week's popular articles, labelled as highlights" do
        create(:article, :past, past_published_at: 1.day.ago, score: 30, title: "Populer Pekan Ini")
        get root_path
        doc = Nokogiri::HTML(response.body)
        expect(doc.at_css(".opini-hero .opini-card--large .opini-card__title a").text).to eq("Populer Pekan Ini")
        expect(doc.at_css(".opini-hero__label").text).to eq(I18n.t("views.opini.hero.label_fallback"))
      end

      it "omits the hero on page 2" do
        featured_article(published_ago: 1.day.ago)
        get root_path, params: { page: 2 }
        expect(response.body).not_to include("opini-hero")
      end
    end

    describe "feed tabs" do
      before { Rails.cache.clear }

      def story_titles
        Nokogiri::HTML(response.body).css("[data-opini-feed-list] .opini-card__title a").map { |a| a.text.strip }
      end

      it "lists the latest articles newest first by default" do
        create(:article, :past, past_published_at: 3.hours.ago, score: 5, title: "Lama")
        create(:article, :past, past_published_at: 1.hour.ago, score: 5, title: "Baru")
        get root_path
        expect(story_titles).to eq(%w[Baru Lama])
      end

      it "terpopuler excludes articles older than 7 days" do
        create(:article, :past, past_published_at: 2.days.ago, score: 20, title: "Minggu Ini")
        create(:article, :past, past_published_at: 9.days.ago, score: 80, title: "Terlalu Lama")
        get root_path, params: { filter: "terpopuler" }
        expect(story_titles).to eq(["Minggu Ini"])
      end

      it "pilihan lists only featured articles" do
        create(:article, :past, past_published_at: 1.day.ago, score: 5, title: "Biasa")
        create(:article, :past, past_published_at: 2.days.ago, score: 5,
                                title: "Unggulan").update_columns(featured: true)
        get root_path, params: { filter: "pilihan" }
        expect(story_titles).to eq(["Unggulan"])
      end

      it "treats an unknown filter like terbaru" do
        create(:article, :past, past_published_at: 1.hour.ago, score: 5, title: "Baru")
        get root_path, params: { filter: "xyz" }
        expect(story_titles).to eq(["Baru"])
      end

      it "shows the empty state for an empty tab and an out-of-range page" do
        get root_path, params: { filter: "pilihan" }
        expect(response.body).to include(I18n.t("views.opini.feed.empty.pilihan"))
        get root_path, params: { page: 999 }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(I18n.t("views.opini.feed.empty.terbaru"))
      end

      it "accepts a non-scalar page parameter" do
        get "/?page[]=2"
        expect(response).to have_http_status(:ok)
      end

      context "with pagination" do # rubocop:disable RSpec/NestedGroups
        let(:per) { Opini::Home::PER_PAGE }

        before do
          (per + 1).times { |i| create(:article, :past, past_published_at: (i + 1).hours.ago, score: 5) }
        end

        it "links to the next page and the second page holds the remainder" do
          get root_path
          doc = Nokogiri::HTML(response.body)
          link = doc.at_css("a[data-opini-load-more][data-no-instant]")
          expect(link["href"]).to eq("/?page=2")
          expect(link.text.strip).to eq(I18n.t("views.opini.feed.load_more"))
          expect(doc.at_css('[data-opini-feed-status][aria-live="polite"]')).to be_present
          # UX3: hero (fallback populer: headline + 4 pendamping) tidak diulang di feed halaman 1
          expect(story_titles.size).to eq(per - (Opini::Home::Queries::HERO_PICKS + 1))

          get root_path, params: { page: 2 }
          list = Nokogiri::HTML(response.body).at_css("[data-opini-feed-list]")
          expect(list["data-loaded-text"]).to eq(I18n.t("views.opini.feed.loaded", count: 1))
          expect(story_titles.size).to eq(1)
          expect(response.body).not_to include("data-opini-load-more")
        end

        it "keeps the filter in the load-more link" do
          Article.find_each { |a| a.update_columns(featured: true) }
          get root_path, params: { filter: "pilihan" }
          link = Nokogiri::HTML(response.body).at_css("a[data-opini-load-more]")
          expect(link["href"]).to eq("/?filter=pilihan&page=2")
        end
      end

      it "has no load-more link when everything fits on one page" do
        create(:article, :past, past_published_at: 1.hour.ago, score: 5)
        get root_path
        expect(response.body).not_to include("data-opini-load-more")
      end
    end

    describe "signed-in users and fragment caches" do
      let(:store) { ActiveSupport::Cache::MemoryStore.new }

      it "renders articles favorited by a user without error" do
        article = create(:article, :past, past_published_at: 1.hour.ago, score: 5, title: "Favorit")
        article.update_columns(favorited_by_user_id: create(:user).id, featured: true)
        sign_in create(:user)
        get root_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Favorit")
      end

      def enable_fragment_cache
        allow(Rails).to receive(:cache).and_return(store)
        allow(ActionController::Base).to receive_messages(perform_caching: true, cache_store: store)
        allow_any_instance_of(ActionController::Base).to receive_messages(perform_caching: true, cache_store: store) # rubocop:disable RSpec/AnyInstance
      end

      %i[signed_in anonymous].each do |first_visitor|
        it "keeps viewer identity out of shared content with a #{first_visitor} first request" do
          viewer = create(:user, name: "Peninjau Cache Unik", username: "peninjau_cache_unik")
          create(:article, :past, past_published_at: 1.hour.ago, score: 5, title: "Cache Uji")
            .update_columns(featured: true, favorited_by_user_id: viewer.id)
          enable_fragment_cache

          %i[signed_in anonymous].rotate(first_visitor == :signed_in ? 0 : 1).each do |visitor|
            visitor == :signed_in ? sign_in(viewer) : sign_out(viewer)
            get root_path, headers: { "X-Loggedin" => visitor == :signed_in ? "logged-in" : "logged-out" }
            expect(response).to have_http_status(:ok)
            doc = Nokogiri::HTML(response.body)
            expect(doc.at_css("body")["data-user-status"]).to eq(visitor == :signed_in ? "logged-in" : "logged-out")
            expect(doc.at_css(".opini-hero").text).to include("Cache Uji")
            expect(doc.at_css(".opini-feed").text).to include("Cache Uji")

            html = visitor == :signed_in ? doc.at_css("main.opini-home").to_html : response.body
            expect(html).not_to include(viewer.name, viewer.username)
          end

          keys = store.instance_variable_get(:@data).keys
          expect(keys.grep(/opini-hero/).size).to eq(2)
          expect(keys.grep(/opini-feed/).size).to eq(2)
        end
      end

      it "keeps current_user out of the opini views and helpers" do
        files = Dir[Rails.root.join("app/views/opini/**/*"), Rails.root.join("app/helpers/opini/**/*")].select do |f|
          File.file?(f)
        end
        offenders = files.select { |f| File.read(f).match?(/current_user|session_current_user_id/) }
        expect(offenders).to be_empty
      end
    end

    describe "sidebar" do
      let(:store) { ActiveSupport::Cache::MemoryStore.new }
      let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }

      before do
        Opini::Setup.call(io: StringIO.new)
        FeatureFlag.disable(:opini_editor) # setup menyalakannya (kanal wajib); spec ini membuat artikel tanpa kanal
        Rails.cache.clear
      end

      def sidebar
        Nokogiri::HTML(response.body).at_css("aside.opini-sidebar")
      end

      def enable_fragment_cache
        allow(Rails).to receive(:cache).and_return(store) # UX3: query ber-cache (tab Pilihan) memakai Rails.cache
        allow(ActionController::Base).to receive_messages(perform_caching: true, cache_store: store)
        allow_any_instance_of(ActionController::Base).to receive_messages(perform_caching: true, cache_store: store) # rubocop:disable RSpec/AnyInstance
      end

      it "shows popular articles numbered, active channels and active writers (topics: see sprint1a_home_spec)" do
        author = create(:user, name: "Penulis Teladan")
        create(:article, :past, user: author, title: "Tulisan Populer", tags: "#{slugs.first}, topikaktif",
                                past_published_at: 1.day.ago, score: 30)
        create(:article, :past, user: author, title: "Tulisan Lain", past_published_at: 2.days.ago, score: 10)
        # UX3: lepas dari dedup hero
        allow(Opini::Home::Queries).to receive(:displayed_ids).and_return(hero: [], resurfaced: [])

        allow(Settings::Opini).to receive(:ranking_widgets_min_articles).and_return(2)

        get root_path
        side = sidebar
        titles = side.css(".opini-widget__title").map { |node| node.text.strip }
        expect(titles).to include(I18n.t("views.opini.sidebar.popular.title"),
                                  I18n.t("views.opini.sidebar.channels.title"),
                                  I18n.t("views.opini.sidebar.authors.title"))
        expect(side.css(".opini-popular .opini-card--compact").size).to eq(2)
        expect(side.at_css(".opini-popular .opini-card__link").text).to eq("Tulisan Populer")
        expect(side.css(".opini-channels li").size).to eq(1) # UX3 (T-06): kanal bernilai 0 disembunyikan
        expect(side.at_css(".opini-channels a[href='/t/#{slugs.first}']")).to be_present
        expect(side.at_css(".opini-authors__name[href='#{author.path}']").text).to eq("Penulis Teladan")
        expect(side.at_css(".opini-authors__latest").text).to eq("Tulisan Populer")
      end

      it "omits suspended writers when the rankings are enabled" do
        allow(Settings::Opini).to receive(:ranking_widgets_min_articles).and_return(1)
        good = create(:user)
        suspended = create(:user)
        suspended.add_role(:suspended)
        create(:article, :past, user: good, past_published_at: 1.day.ago, score: 5)
        create(:article, :past, user: suspended, past_published_at: 1.day.ago, score: 5)

        get root_path
        expect(sidebar.css(".opini-authors__name").pluck("href")).to eq([good.path])
      end

      it "serves a cache hit without running any home query" do
        enable_fragment_cache
        create(:article, :past, title: "Cache Hit", tags: slugs.first, past_published_at: 1.day.ago, score: 5)
        get root_path
        expect(response.body).to include("Cache Hit")

        queries = []
        callback = lambda { |*args|
          sql = args.last[:sql]
          queries << sql if sql.match?(/FROM "(articles|taggings|tags)"|FROM "users"/i)
        }
        ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { get root_path }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Cache Hit")
        expect(queries).to be_empty
      end

      it "does not use per-viewer helpers inside the sidebar partials" do
        offenders = Dir[Rails.root.join("app/views/opini/home/_sidebar*")].select do |file|
          File.read(file).match?(/current_user|user_signed_in\?|session/)
        end
        expect(offenders).to be_empty
      end
    end

    describe "locale" do
      it "renders the English labels under /locale/en" do
        get "/locale/en"
        follow_redirect! while response.redirect?
        expect(response.body).to include(I18n.t("views.opini.feed.tabs.terbaru", locale: :en))
      end

      it "renders English labels with I18n.with_locale" do
        I18n.with_locale(:en) { get root_path }
        labels = Nokogiri::HTML(response.body).css(".opini-feed-tabs a").map { |a| a.text.strip }
        expect(labels).to include("Latest")
      end
    end

    describe "format negotiation" do
      it "serves the opini home for Accept: */*" do
        get root_path, headers: { "Accept" => "*/*" }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("opini-home")
      end

      it "serves the opini home for a browser-like Accept header" do
        get root_path, headers: { "Accept" => "text/html,application/xhtml+xml,*/*;q=0.8" }
        expect(response.body).to include("opini-home")
      end

      it "does not serve the opini home for JSON" do
        get root_path, headers: { "Accept" => "application/json" }
        expect(response.body).not_to include("opini-home")
      end
    end

    # Fork Opini Portal (OD-18): slot billboard async di beranda Opini.
    describe "billboard slots (OD-18)" do
      def doc
        Nokogiri::HTML(response.body)
      end

      def slot(area)
        doc.css(%([data-async-url="#{billboard_path(placement_area: area)}"]))
      end

      def feature(count)
        Array.new(count) do |i|
          article = create(:article, :past, past_published_at: (i + 1).hours.ago, score: 10 + i)
          article.update_columns(featured: true)
          article
        end
      end

      before { Rails.cache.clear }

      it "loads the billboard pack and renders feed_first outside the swappable feed on page 1 only" do
        get root_path
        expect(doc.css("script[src*='billboard']")).to be_present
        expect(slot("feed_first").size).to eq(1)
        expect(doc.css("[data-opini-feed] [data-async-url]")).to be_empty
        expect(doc.at_css(".opini-home__feed-bb")["class"]).to include("feed-bb-c")

        get root_path, params: { page: 2 }
        expect(slot("feed_first")).to be_empty
      end

      it "renders the hero side with sidebar_right and a compact fallback without the hero article (no picks)" do
        hero = feature(1).first
        other = create(:article, :past, past_published_at: 3.hours.ago, score: 7)
        get root_path
        side = doc.at_css(".opini-hero__side")
        expect(side).to be_present
        expect(side.css(%([data-async-url="#{billboard_path(placement_area: :sidebar_right)}"])).size).to eq(1)
        fallback = side.at_css(".opini-hero__fallback")
        expect(fallback.text).to include(I18n.t("views.opini.sidebar.popular.title"))
        expect(fallback.css("a").pluck("href").join).to include(other.path)
        expect(fallback.css("a").pluck("href").join).not_to include(hero.path)
        expect(slot("sidebar_right").size).to eq(1)
      end

      it "falls back to the latest title when no article is scored this week" do
        feature(1)
        old = create(:article, :past, past_published_at: 20.days.ago, score: 7)
        get root_path
        fallback = doc.at_css(".opini-hero__side .opini-hero__fallback")
        expect(fallback.text).to include(I18n.t("views.opini.hero.latest_title"))
        expect(fallback.css("a").pluck("href").join).to include(old.path)
      end

      it "omits the hero side but fills the sidebar when the hero has picks" do
        feature(3)
        # Sidebar hanya ada bila ada widget.
        allow(Opini::Home::Queries).to receive(:ranking_widgets_visible?).and_return(true)
        get root_path
        expect(doc.at_css(".opini-hero__side")).to be_nil
        expect(slot("sidebar_right").size).to eq(1)
        expect(slot("sidebar_right_second").size).to eq(1)
        expect(slot("sidebar_right_third").size).to eq(1)
        expect(doc.css(".opini-sidebar [data-async-url]").size).to eq(3)
      end

      it "never renders sidebar_right twice, and not in the sidebar without picks" do
        feature(1)
        create(:article, :past, past_published_at: 3.hours.ago, score: 7)
        get root_path
        expect(slot("sidebar_right").size).to eq(1)
        sidebar_url = billboard_path(placement_area: :sidebar_right)
        expect(doc.css(".opini-sidebar").css(%([data-async-url="#{sidebar_url}"]))).to be_empty
      end

      it "renders identical HTML for signed-in and signed-out visitors" do
        feature(3)
        get root_path
        anon = doc.css("main.opini-home").to_html
        sign_in create(:user)
        get root_path
        expect(doc.css("main.opini-home").to_html).to eq(anon)
      end

      it "uses a single column hero without picks or fallback" do
        feature(1)
        get root_path
        expect(doc.at_css(".opini-hero")["class"]).to include("opini-hero--solo")
        expect(doc.at_css(".opini-hero__fallback")).to be_nil
      end
    end

    %w[/latest /top/week /curated].each do |path|
      it "keeps #{path} on the stock feed" do
        get path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('id="index-container"')
        expect(response.body).not_to include("opini-home")
      end
    end
  end
end
