require "rails_helper"

# Fork Opini Portal (OD-19 Fase 1): section kurasi di bawah feed + lingkaran story.
RSpec.describe "Opini home sections" do
  let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }
  let(:channel) { slugs.first }
  let(:store) { ActiveSupport::Cache::MemoryStore.new }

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

  def article(tags:, ago: 1.day, score: 5, **attrs)
    create(:article, :past, tags: tags, past_published_at: ago.ago, score: score, **attrs)
  end

  def section_titles
    doc.css("h2.opini-section__title").map { |h| h.text.strip }
  end

  context "without any content" do
    it "renders story circles for official channels and no section headings" do
      get root_path
      expect(response).to have_http_status(:ok)
      links = doc.css(".opini-stories__link").pluck("href")
      expect(links).to eq(Settings::Opini.primary_channels.map { |s| "/t/#{s}" })
      expect(section_titles).to be_empty
      expect(doc.css(".opini-section")).to be_empty
    end

    it "keeps the OD-18 feed billboard slot exactly once" do
      get root_path
      expect(doc.css(".opini-home__feed-bb").size).to eq(1)
    end
  end

  context "with content" do
    before do
      create(:tag, name: "pilkada", pretty_name: "Pilkada <b>2026</b>", short_summary: "Ringkasan pilkada")
      create(:tag, name: "gizi", supported: true, short_summary: "Soal gizi anak", hotness_score: 5)
      Settings::Opini.clear_cache
    end

    it "renders every section in order with its data" do
      Opini::Config.set("liputan_tags", "pilkada")
      6.times { |i| article(tags: "#{slugs[i]}, pilkada", ago: (i + 1).days, score: 10 + i) }
      # Hero memakai 5 featured terbaru; Artikel Pilihan memakai sisanya (satu per kanal).
      7.times { |i| article(tags: slugs[i], ago: (i + 1).hours, score: 9).update_columns(featured: true) }
      get root_path

      expect(section_titles).to include(I18n.t("views.opini.picks.title"), I18n.t("views.opini.liputan.title"),
                                        I18n.t("views.opini.popular_grid.title"), I18n.t("views.opini.topics.title"))
      order = %w[picks opini-channel liputan popular-grid topics].map do |name|
        doc.css("main .opini-section").index { |node| node["class"].split.include?("opini-#{name}") }
      end
      expect(order.compact).to eq(order.compact.sort)
      expect(order.first).to be_present
      home_sections = doc.at_css("main.opini-home").element_children
      expect(home_sections.index { |node| node.matches?(".opini-picks") })
        .to be < home_sections.index { |node| node.matches?(".opini-home__body") }
      expect(doc.css(".opini-liputan .opini-card").size).to be >= 1
      expect(doc.at_css(".opini-liputan__summary").text).to eq("Ringkasan pilkada")
      expect(doc.css(".opini-popular-grid .opini-card--compact").size).to be_between(1, 6)
      expect(doc.css(".opini-topics__link").pluck("href")).to include("/t/gizi")
      expect(doc.css(".opini-home__feed-bb").size).to eq(1)
    end

    it "places discovery sections after the feed body and only on page 1" do
      article(tags: slugs[0], score: 12)
      get root_path
      main = doc.at_css("main.opini-home")
      kids = main.element_children.map { |n| n["class"].to_s.split }
      expect(kids.index { |c| c.include?("opini-home__body") }).to be < kids.index { |c| c.include?("opini-topics") }
      expect(main.element_children.first(2).pluck("class")).to include("opini-stories")

      get root_path, params: { page: 2 }
      expect(doc.css(".opini-section, .opini-stories")).to be_empty
    end

    it "escapes tag names (XSS) in stories, liputan and topics" do
      Tag.find_by!(name: "pilkada").update_columns(pretty_name: "<script>alert(1)</script>")
      Opini::Config.set("story_tags", "pilkada")
      Opini::Config.set("liputan_tags", "pilkada")
      Opini::Config.set("topic_tags", "pilkada")
      article(tags: "pilkada", score: 8)
      get root_path
      expect(response.body).not_to include("<script>alert(1)</script>")
      expect(response.body).to include("&lt;script&gt;alert(1)&lt;/script&gt;")
    end

    it "changes story and topic content when the admin settings change" do
      Opini::Config.set("story_tags", "gizi pilkada hilang")
      Opini::Config.set("topic_tags", "pilkada")
      get root_path
      expect(doc.css(".opini-stories__link").pluck("href")).to eq(["/t/gizi", "/t/pilkada"])
      expect(doc.css(".opini-topics__link").pluck("href")).to eq(["/t/pilkada"])
    end

    it "falls back to official channels for stories and supported tags for topics" do
      get root_path
      expect(doc.css(".opini-stories__link").size).to eq(6)
      expect(doc.css(".opini-topics__link").pluck("href")).to include("/t/gizi")
    end

    it "serves identical HTML to signed-in and anonymous visitors, even with fragment caches" do
      Opini::Config.set("liputan_tags", "pilkada")
      article(tags: "#{slugs[0]}, pilkada", score: 11).update_columns(featured: true)
      article(tags: "#{slugs[1]}, pilkada", score: 7)
      allow(Rails).to receive(:cache).and_return(store)
      allow(ActionController::Base).to receive_messages(perform_caching: true, cache_store: store)
      allow_any_instance_of(ActionController::Base).to receive_messages(perform_caching: true, cache_store: store) # rubocop:disable RSpec/AnyInstance

      extract = lambda do
        main = doc.at_css("main.opini-home")
        [".opini-stories", ".opini-section"].flat_map { |css| main.css(css).map(&:to_html) }
      end
      user = create(:user)
      get root_path
      anonymous = extract.call
      sign_in user
      get root_path
      expect(extract.call).to eq(anonymous)
      expect(anonymous).not_to be_empty
    end
  end

  it "does not call current_user in the new partials" do
    names = %w[stories sections channels liputan picks popular_grid topics section_header]
    files = names.map { |name| Rails.root.join("app/views/opini/home/_#{name}.html.erb") }
    forbidden = /current_user|user_signed_in\?|session_current_user_id/
    expect(files.select { |f| File.read(f).match?(forbidden) }).to be_empty
  end
end
