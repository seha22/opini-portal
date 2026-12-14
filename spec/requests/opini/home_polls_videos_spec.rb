require "rails_helper"

# Fork Opini Portal (OD-19 Fase 2): Ikuti Polling Ini + Tonton Video Populer di beranda.
RSpec.describe "Opini home poll and videos" do
  let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }
  let(:store) { ActiveSupport::Cache::MemoryStore.new }
  let(:id1) { "dQw4w9WgXcQ" }
  let(:id2) { "abcdefghijk" }

  before do
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(true)
    Opini::Setup.call(io: StringIO.new)
    FeatureFlag.disable(:opini_editor)
    Rails.cache.clear
  end

  after { Settings::Opini.clear_cache }

  def doc
    Nokogiri::HTML(response.body)
  end

  def poll_article(title: "Tulisan Berpoll", options: %w[Setuju Tidak], prompt: "Setuju atau tidak?", **poll_attrs)
    article = create(:article, :past, title: title, tags: slugs.first, past_published_at: 1.day.ago, score: 5)
    poll = create(:poll, article: article, prompt_markdown: prompt, poll_options_input_array: options, **poll_attrs)
    [article, poll]
  end

  describe "poll" do
    it "shows a preview linking to the article poll anchor" do
      article, poll = poll_article(options: %w[A B C])
      get root_path
      section = doc.at_css(".opini-poll")
      expect(section).to be_present
      expect(section.at_css("h2").text).to eq(I18n.t("views.opini.poll.title"))
      expect(section.text).to include("Setuju atau tidak?").and include(article.title)
      expect(section.css(".opini-poll__option").map { |n| n.text.strip }).to eq(%w[A B C])
      expect(section.at_css("a.opini-poll__cta")["href"]).to eq("#{article.path}#poll_#{poll.id}")
      expect(section.css("form, input, button, select, textarea")).to be_empty
    end

    it "limits options to 6 and says how many more" do
      poll_article(options: %w[1 2 3 4 5 6 7 8])
      get root_path
      expect(doc.css(".opini-poll__option").size).to eq(6)
      expect(doc.at_css(".opini-poll__more").text).to include("2")
    end

    it "is hidden when no eligible poll exists, and has no page 2" do
      get root_path
      expect(doc.css(".opini-poll")).to be_empty
      poll_article
      get root_path, params: { page: 2 }
      expect(doc.css(".opini-poll")).to be_empty
    end

    it "escapes poll prompt and option text" do
      poll_article(prompt: "<script>alert(1)</script> **x**", options: ["<img src=x onerror=alert(2)>", "ok"])
      get root_path
      expect(response.body).not_to include("<script>alert(1)</script>")
      expect(response.body).not_to include("<img src=x onerror=alert(2)>")
      expect(doc.css(".opini-poll__option").first.text).to include("<img src=x onerror=alert(2)>")
      expect(doc.at_css(".opini-poll__prompt").text).to include("<script>alert(1)</script>")
    end

    it "does not show vote counts or per-user state" do
      _article, poll = poll_article
      poll.update_columns(poll_votes_count: 123)
      get root_path
      expect(doc.at_css(".opini-poll").text).not_to include("123")
    end
  end

  describe "videos" do
    def set_videos(text)
      Opini::Config.set("video_urls", text)
    end

    it "renders vertical Shorts and 16:9 cards built only from validated ids" do
      set_videos("https://youtu.be/#{id1} | Video <b>satu</b>\nhttps://www.youtube.com/shorts/#{id2}")
      get root_path
      section = doc.at_css(".opini-videos")
      expect(section.at_css("h2").text).to eq(I18n.t("views.opini.videos.title"))
      links = section.css("a[data-opini-video]")
      expect(links.pluck("data-opini-video")).to eq([id1, id2])
      expect(links.pluck("data-opini-video-vertical")).to eq(%w[false true])
      expect(links.pluck("href")).to eq(
        ["https://www.youtube.com/watch?v=#{id1}", "https://www.youtube.com/watch?v=#{id2}"],
      )
      expect(links.first["class"]).not_to include("--vertical")
      expect(links.last["class"]).to include("opini-videos__card--vertical")
    end

    it "renders safe links, lazy thumbnails, play icon and escaped titles" do
      set_videos("https://youtu.be/#{id1} | Video <b>satu</b>\nhttps://www.youtube.com/shorts/#{id2}")
      get root_path
      links = doc.css(".opini-videos a[data-opini-video]")
      expect(links).to all(satisfy { |a| a["target"] == "_blank" && a["rel"] == "noopener noreferrer" })
      img = links.first.at_css("img")
      expect(img["src"]).to eq("https://img.youtube.com/vi/#{id1}/hqdefault.jpg")
      expect(img["loading"]).to eq("lazy")
      expect(img["alt"]).to eq("")
      expect(img["referrerpolicy"]).to eq("no-referrer")
      expect(links.first.at_css(".opini-videos__title").text.strip).to eq("Video <b>satu</b>")
      expect(links.last.at_css(".opini-videos__title").text.strip).to eq(I18n.t("views.opini.videos.default_title"))
      expect(links.first.at_css("svg")).to be_present
    end

    it "escapes titles (XSS) and creates no iframe or third party script server-side" do
      set_videos("https://youtu.be/#{id1} | <script>alert(1)</script>")
      get root_path
      expect(response.body).not_to include("<script>alert(1)</script>")
      expect(response.body).to include("&lt;script&gt;alert(1)&lt;/script&gt;")
      section = doc.at_css(".opini-videos")
      expect(section.css("iframe, script")).to be_empty
      expect(response.body).not_to include("youtube-nocookie.com")
    end

    it "never builds URLs from raw stored input" do
      Settings::Opini.set_video_urls(["https://evil.com/x\"onmouseover=\"alert(1)", "javascript:alert(1)"])
      Settings::Opini.clear_cache
      get root_path
      expect(doc.css(".opini-videos")).to be_empty
      expect(response.body).not_to include("evil.com")
    end

    it "is hidden without videos and on page 2" do
      get root_path
      expect(doc.css(".opini-videos")).to be_empty
      set_videos("https://youtu.be/#{id1}")
      get root_path, params: { page: 2 }
      expect(doc.css(".opini-videos")).to be_empty
    end

    it "refreshes when the admin changes the list" do
      set_videos("https://youtu.be/#{id1}")
      get root_path
      expect(doc.css("[data-opini-video]").size).to eq(1)
      set_videos("https://youtu.be/#{id1}\nhttps://youtu.be/#{id2}")
      get root_path
      expect(doc.css("[data-opini-video]").size).to eq(2)
    end

    it "does not set a restrictive CSP that would block YouTube frames or thumbnails" do
      set_videos("https://youtu.be/#{id1}")
      get root_path
      csp = response.headers["Content-Security-Policy"].to_s
      expect(csp).not_to match(/default-src|frame-src|img-src/)
    end
  end

  it "orders sections: popular, poll, videos, topics, only once each" do
    poll_article
    Opini::Config.set("video_urls", "https://youtu.be/#{id1}")
    create(:tag, name: "gizi", supported: true, hotness_score: 5)
    6.times { |i| create(:article, :past, tags: slugs[i], past_published_at: (i + 1).days.ago, score: 10 + i) }
    get root_path
    classes = doc.css("main .opini-section").map { |n| n["class"].split }
    index = ->(name) { classes.index { |c| c.include?(name) } }
    expect(index.call("opini-poll")).to be > index.call("opini-popular-grid")
    expect(index.call("opini-videos")).to be > index.call("opini-poll")
    expect(index.call("opini-topics")).to be > index.call("opini-videos")
    expect(doc.css(".opini-poll").size).to eq(1)
    expect(doc.css(".opini-videos").size).to eq(1)
  end

  it "serves identical HTML to signed-in and anonymous visitors, even with fragment caches" do
    poll_article
    Opini::Config.set("video_urls", "https://youtu.be/#{id1} | Satu")
    allow(Rails).to receive(:cache).and_return(store)
    allow(ActionController::Base).to receive_messages(perform_caching: true, cache_store: store)
    allow_any_instance_of(ActionController::Base).to receive_messages(perform_caching: true, cache_store: store) # rubocop:disable RSpec/AnyInstance

    extract = -> { doc.css(".opini-poll, .opini-videos").map(&:to_html) }
    get root_path
    anonymous = extract.call
    expect(anonymous.size).to eq(2)
    sign_in create(:user)
    get root_path
    expect(extract.call).to eq(anonymous)
  end

  it "does not call current_user in the new partials" do
    files = %w[poll videos].map { |name| Rails.root.join("app/views/opini/home/_#{name}.html.erb") }
    forbidden = /current_user|user_signed_in\?|session_current_user_id/
    expect(files.select { |f| File.read(f).match?(forbidden) }).to be_empty
  end
end
