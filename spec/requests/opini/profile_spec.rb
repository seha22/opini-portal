require "rails_helper"

RSpec.describe "Opini author profile" do
  let(:author) { create(:user, name: "Dina Pratiwi", twitter_username: nil) }
  let(:channel) { Opini::Channels.slugs.first }

  def set_flag(enabled)
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_profile).and_return(enabled)
  end

  def doc
    Nokogiri::HTML(response.body)
  end

  # Gaya editor v2 (tanpa front matter): title/published pabrik bersifat transient, jadi diisi manual.
  def publish(title, user: author, published_at: nil, **attrs)
    article = build(:article, user: user, body_markdown: "Isi tulisan #{title}.", with_main_image: false,
                              with_tags: false)
    article.assign_attributes({ title: title, published: true, tag_list: channel }.merge(attrs))
    article.save!
    # Validasi menolak published_at lampau saat create, jadi diubah setelah tersimpan.
    article.update_columns(published_at: published_at) if published_at
    article
  end

  def current_tab_hrefs
    doc.css("nav.opini-profile__tabs a[aria-current='page']").pluck("href")
  end

  def titles
    doc.css(".opini-feed__list .opini-card__link").map { |node| node.text.strip }
  end

  before do
    Rails.cache.clear
    Opini::Setup::CHANNELS.each { |c| create(:tag, name: c[:slug], supported: true) }
  end

  context "when the opini_profile flag is off" do
    before { set_flag(false) }

    it "renders the stock Forem profile untouched" do
      get "/#{author.username}"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('id="user-follow-butt"')
      expect(response.body).not_to include("opini-profile")
    end
  end

  context "when the opini_profile flag is on" do
    before { set_flag(true) }

    it "renders the header: name, @username, bio, place, role and joined date" do
      author.profile.update!(summary: "Penulis lepas soal ekonomi.", location: "Bandung")
      author.profile.update!(data: author.profile.data.merge("employment_title" => "Wartawan lepas"))
      get "/#{author.username}"
      expect(response).to have_http_status(:ok)
      header = doc.at_css("header.opini-profile__header")
      expect(header.at_css("h1").text).to include("Dina Pratiwi")
      expect(header.at_css(".opini-profile__handle").text).to eq("@#{author.username}")
      expect(header.at_css(".opini-profile__bio").text).to eq("Penulis lepas soal ekonomi.")
      facts = header.css(".opini-profile__facts li").map { |li| li.text.strip }
      expect(facts).to include("Wartawan lepas", "Bandung")
      expect(facts.last).to start_with(I18n.t("views.opini.profile.joined", date: "").strip)
      expect(header.at_css("img.opini-profile__avatar")["width"]).to eq("112")
    end

    it "renders labelled stats: published posts, followers and reactions" do
      publish("Tulisan Satu")
      publish("Tulisan Dua", public_reactions_count: 4)
      get "/#{author.username}"
      stats = doc.css(".opini-profile__stat").to_h { |s| [s.at_css("dt").text, s.at_css("dd").text] }
      expect(stats[I18n.t("views.opini.profile.stats.articles")]).to eq("2")
      expect(stats[I18n.t("views.opini.profile.stats.followers")]).to eq("0")
      expect(stats[I18n.t("views.opini.profile.stats.reactions")]).to eq("4")
    end

    it "omits role and place when the profile has none, and shows a neutral bio fallback (UX5)" do
      get "/#{author.username}"
      facts = doc.css(".opini-profile__facts li")
      expect(facts.size).to eq(1)
      bio = doc.at_css(".opini-profile__bio--empty")
      expect(bio.text).to include(I18n.t("views.opini.profile.about.no_bio"))
    end

    it "renders the owner bio prompt hidden and identical for every viewer, never per-viewer data (UX5)" do
      get "/#{author.username}"
      prompt = doc.at_css(".opini-profile__bio--empty a[data-opini-owner-id]")
      expect(prompt["data-opini-owner-id"]).to eq(author.id.to_s)
      expect(prompt["href"]).to eq("/settings/profile")
      expect(prompt.has_attribute?("hidden")).to be(true)
      expect(prompt.text).to eq(I18n.t("views.opini.profile.complete_bio"))
      anonymous_body = response.body

      sign_in author
      get "/#{author.username}"
      expect(response.body.gsub(/csrf-token[^>]*>/, "")).to include(prompt.to_html)
      expect(anonymous_body).to include(prompt.to_html)
    end

    it "does not render fallback or prompt when the profile has a bio (UX5)" do
      author.profile.update!(summary: "Penulis lepas soal ekonomi.")
      get "/#{author.username}"
      expect(doc.at_css(".opini-profile__bio--empty")).to be_nil
      expect(doc.at_css("[data-opini-owner-id]")).to be_nil
      expect(doc.at_css(".opini-profile__bio").text).to eq("Penulis lepas soal ekonomi.")
    end

    it "counts the follower total and the reactions received" do
      publish("Dengan Reaksi", public_reactions_count: 7)
      create(:follow, follower: create(:user), followable: author)
      get "/#{author.username}"
      stats = doc.css(".opini-profile__stat").map { |s| s.at_css("dd").text }
      expect(stats).to eq(%w[1 1 7])
    end

    it "uses the stock Follow button (no duplicate ids) plus a WhatsApp and copy-link share block" do
      get "/#{author.username}"
      button = doc.at_css(".opini-profile__follow button.follow-action-button")
      expect(JSON.parse(button["data-info"])).to include("id" => author.id, "className" => "User")
      share = doc.at_css(".opini-profile .opini-share--profile")
      expect(share.at_css("a.opini-share__button--whatsapp")["href"]).to start_with("https://wa.me/?text=")
      expect(CGI.unescape(share.at_css("a.opini-share__button--whatsapp")["href"])).to include(user_url(author))
      expect(share.at_css("[data-opini-copy-link]")["data-url"]).to eq(user_url(author))
      ids = doc.css("[id]").pluck("id")
      expect(ids.size).to eq(ids.uniq.size)
      expect(doc.at_css("##{share['aria-labelledby']}")).to be_present
    end

    it "keeps the stock profile actions menu (report abuse) for moderation" do
      get "/#{author.username}"
      expect(doc.at_css("#user-profile-dropdown")).to be_present
      expect(doc.at_css(".report-abuse-link-wrapper")["data-path"]).to include("/report-abuse")
    end

    describe "tabs" do
      it "renders three tab links, with the default marked aria-current" do
        get "/#{author.username}"
        links = doc.css("nav.opini-profile__tabs a")
        expect(links.pluck("href")).to eq(["/#{author.username}", "/#{author.username}?filter=pilihan",
                                           "/#{author.username}?filter=tentang"])
        expect(links.map { |a| a.text.strip }).to eq(%w[terbit pilihan tentang].map do |k|
                                                       I18n.t("views.opini.profile.tabs.#{k}")
                                                     end)
        expect(doc.css("nav.opini-profile__tabs a[aria-current='page']").pluck("href")).to eq(["/#{author.username}"])
        expect(doc.at_css("nav.opini-profile__tabs")["aria-label"]).to eq(I18n.t("views.opini.profile.tabs.aria_label"))
      end

      it "falls back to the default tab on an unknown filter" do
        publish("Ada")
        get "/#{author.username}", params: { filter: "xyz", page: ["2"] }
        expect(response).to have_http_status(:ok)
        expect(doc.css("nav.opini-profile__tabs a[aria-current='page']").pluck("href")).to eq(["/#{author.username}"])
        expect(titles).to eq(["Ada"])
      end

      it "lists only published full posts of this author, newest first, with the list card variant" do
        old = publish("Lama", published_at: 3.days.ago)
        publish("Baru")
        publish("Draf", published: false)
        publish("Milik Orang Lain", user: create(:user))
        get "/#{author.username}"
        expect(titles).to eq(["Baru", old.title])
        expect(doc.css(".opini-feed__list .opini-card--list").size).to eq(2)
      end

      it "shows a friendly message when the author has no published posts" do
        get "/#{author.username}"
        expect(doc.at_css(".opini-feed__empty").text).to eq(I18n.t("views.opini.profile.empty.terbit",
                                                                   name: author.name))
      end

      it "shows only featured posts in the Pilihan tab, and a friendly message when none" do
        publish("Biasa")
        publish("Sorotan", featured: true)
        get "/#{author.username}", params: { filter: "pilihan" }
        expect(titles).to eq(["Sorotan"])
        expect(current_tab_hrefs).to eq(["/#{author.username}?filter=pilihan"])

        Article.where(user_id: author.id).update_all(featured: false)
        Rails.cache.clear
        get "/#{author.username}", params: { filter: "pilihan" }
        expect(doc.at_css(".opini-feed__empty").text).to eq(I18n.t("views.opini.profile.empty.pilihan",
                                                                   name: author.name))
      end

      it "paginates with a progressive-enhancement 'Muat lagi' link that keeps the tab" do
        stub_const("Opini::AuthorProfile::PER_PAGE", 2)
        3.times { |i| publish("Tulisan #{i}", published_at: (i + 1).hours.ago) }
        get "/#{author.username}"
        expect(titles.size).to eq(2)
        more = doc.at_css("a[data-opini-load-more]")
        expect(more["href"]).to eq("/#{author.username}?page=2")
        get more["href"]
        expect(titles.size).to eq(1)
        expect(doc.at_css("a[data-opini-load-more]")).to be_nil
      end

      it "renders the About tab with full bio, join date, place, role, website and social links" do
        author.profile.update!(summary: "Bio lengkap penulis.", location: "Medan", website_url: "https://dina.example.com")
        get "/#{author.username}", params: { filter: "tentang" }
        about = doc.at_css("section.opini-about")
        expect(about.at_css(".opini-about__bio").text).to eq("Bio lengkap penulis.")
        facts = about.css("dt").map(&:text)
        expect(facts).to include(*%w[joined location website].map { |key| I18n.t("views.opini.profile.about.#{key}") })
        link = about.at_css("dd a[href='https://dina.example.com']")
        expect(link["rel"]).to include("noopener")
        expect(link["target"]).to eq("_blank")
        expect(current_tab_hrefs).to eq(["/#{author.username}?filter=tentang"])
        expect(doc.at_css(".opini-feed")).to be_nil
      end

      it "shows a friendly note in About when there is no bio" do
        get "/#{author.username}", params: { filter: "tentang" }
        expect(doc.at_css(".opini-about__bio").text).to eq(I18n.t("views.opini.profile.about.no_bio"))
        expect(doc.at_css("[data-opini-owner-id='#{author.id}'][hidden]")).to be_present # UX5
      end
    end

    describe "meta and robots" do
      it "emits canonical, Open Graph and Twitter meta, and omits twitter:creator without a handle" do
        author.profile.update!(summary: "Ringkas.")
        get "/#{author.username}"
        meta = ->(attr, name) { doc.at_css("meta[#{attr}='#{name}']")&.[]("content") }
        expect(doc.at_css("link[rel='canonical']")["href"]).to eq(user_url(author))
        expect(meta.call("property", "og:title")).to include("Dina Pratiwi")
        expect(meta.call("property", "og:type")).to eq("profile")
        expect(meta.call("name", "description")).to eq("Ringkas.")
        expect(meta.call("name", "twitter:card")).to eq("summary_large_image")
        expect(doc.at_css("meta[name='twitter:creator']")).to be_nil
        expect(doc.at_css("meta[name='robots'][content='noindex']")).to be_nil
      end

      it "falls back to a generic description when there is no bio" do
        get "/#{author.username}"
        expect(doc.at_css("meta[name='description']")["content"]).to include("Dina Pratiwi")
      end

      it "includes twitter:creator when the author has a handle" do
        author.update_columns(twitter_username: "dina_p")
        get "/#{author.username}"
        expect(doc.at_css("meta[name='twitter:creator']")["content"]).to eq("@dina_p")
      end

      it "marks profiles with a negative score as noindex" do
        author.update_columns(score: -10)
        get "/#{author.username}"
        expect(doc.at_css("meta[name='robots'][content='noindex']")).to be_present
      end

      it "sets the title from the author name" do
        get "/#{author.username}"
        expect(doc.at_css("head title").text).to include("Dina Pratiwi")
      end
    end

    describe "access rules and caching" do
      it "keeps the stock behaviour for ?view=comments" do
        get "/#{author.username}", params: { view: "comments" }
        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("opini-profile")
      end

      it "is not found for a suspended author who has no published content, when signed out" do
        author.add_role(:suspended)
        expect { get "/#{author.username}" }.to raise_error(ActiveRecord::RecordNotFound)
      end

      it "still renders (noindex) for a suspended author with published content" do
        publish("Masih Ada")
        author.add_role(:suspended)
        get "/#{author.username}"
        expect(response).to have_http_status(:ok)
        expect(doc.at_css("meta[name='robots'][content='noindex']")).to be_present
      end

      it "sets profile surrogate keys and a short edge TTL, with the same list for anonymous and signed-in viewers" do
        publish("Untuk Semua")
        get "/#{author.username}"
        expect(response.headers["Surrogate-Key"].to_s).to include(author.profile_cache_keys.first)
        expect(response.headers["Surrogate-Control"].to_s).to include("max-age=60")
        anon_list = doc.at_css(".opini-feed__list").to_html.gsub(/\s+/, " ")
        sign_in create(:user)
        Rails.cache.clear
        get "/#{author.username}"
        expect(doc.at_css(".opini-feed__list").to_html.gsub(/\s+/, " ")).to eq(anon_list)
      end

      it "does not use the unknown ?tab= param (not in the Fastly safe list)" do
        publish("Biasa")
        publish("Sorotan", featured: true)
        get "/#{author.username}", params: { tab: "pilihan" }
        expect(titles).to include("Biasa")
      end
    end
  end
end
