require "rails_helper"

RSpec.describe "Opini writer badges", sidekiq: :fake do
  let(:author) { create(:user) }
  let!(:article) { create(:article, user: author, featured: true, score: 20, with_main_image: false) }
  let(:badge) { create(:badge, slug: Opini::WriterBadge::SLUG) }
  let(:badge_enabled) { true }
  let(:surfaces) do
    {
      "/#{author.username}" => [".opini-profile__header"],
      article.path => [".crayons-article__header__author", ".opini-author__main"],
      "/" => [".opini-feed .opini-card"]
    }
  end

  before do
    Rails.cache.clear
    %i[opini_home opini_profile opini_article].each do |flag|
      allow(FeatureFlag).to receive(:enabled?).with(flag).and_return(true)
    end
    allow(FeatureFlag).to receive(:enabled?).with(Opini::WriterBadge::FLAG).and_return(badge_enabled)
  end

  def verify_surfaces(show_badge:)
    surfaces.each do |path, selectors|
      get path
      expect(response).to have_http_status(:ok)
      expect(response.headers["Surrogate-Key"].split).to include(Opini::WriterBadge::SURROGATE_KEY)
      html = Nokogiri::HTML(response.body)
      selectors.each do |selector|
        surface = html.at_css(selector)
        expect(surface).to be_present
        link = surface.at_css("a[data-writer-badge]")
        if show_badge
          expect(link["href"]).to eq(Opini::WriterBadge::PAGE_PATH)
          expect(link.text.strip).to eq(I18n.t("opini.badges.label"))
        else
          expect(link).to be_nil
        end
      end
    end
  end

  it "links to the criteria on the profile, article byline, author box and home card for a holder" do
    create(:badge_achievement, badge: badge, user: author)
    verify_surfaces(show_badge: true)
  end

  it "keeps the same surfaces without a badge for a non-holder" do
    verify_surfaces(show_badge: false)
  end

  it "serves the public criteria with the draft banner" do
    Opini::Setup.ensure_badges_page(StringIO.new)

    get Opini::WriterBadge::PAGE_PATH
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Lencana Penulis Terpercaya", "DRAFT", "60 hari", "KTP")
  end

  context "when the badge flag is off" do
    let(:badge_enabled) { false }

    it "omits the Opini badge even for a holder" do
      create(:badge_achievement, badge: badge, user: author)
      verify_surfaces(show_badge: false)
    end
  end
end
