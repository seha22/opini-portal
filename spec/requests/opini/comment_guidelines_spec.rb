require "rails_helper"

RSpec.describe "Opini comment guidelines" do
  let(:slugs) { Opini::Setup::CHANNELS.pluck(:slug) }
  let(:article) { create(:article, tags: slugs.first, score: 10) }

  def set_flag(enabled)
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_article).and_return(enabled)
  end

  before do
    Rails.cache.clear
    slugs.each { |slug| create(:tag, name: slug, supported: true) }
  end

  it "is not rendered when the opini_article flag is off" do
    set_flag(false)
    get article.path
    expect(response.body).not_to include("opini-comment-guidelines")
  end

  context "when the opini_article flag is on" do
    before { set_flag(true) }

    it "renders one summary with a link to the full guidelines, above the comment area" do
      get article.path
      doc = Nokogiri::HTML(response.body)
      expect(doc.css("aside.opini-comment-guidelines").size).to eq(1)
      expect(doc.at_css(".opini-comment-guidelines__title").text).to eq(I18n.t("views.opini.comment_guidelines.title"))
      expect(doc.css(".opini-comment-guidelines__list li").size).to eq(4)
      expect(doc.at_css(".opini-comment-guidelines__more")["href"]).to eq("/code-of-conduct")
      expect(response.body.index("opini-comment-guidelines")).to be < response.body.index('id="comments"')
    end

    it "does not vary by viewer (no per-user data)" do
      get article.path
      anonymous = Nokogiri::HTML(response.body).at_css("aside.opini-comment-guidelines").to_html
      sign_in create(:user)
      get article.path
      expect(Nokogiri::HTML(response.body).at_css("aside.opini-comment-guidelines").to_html).to eq(anonymous)
    end

    it "is omitted when comments are turned off" do
      article.update_columns(show_comments: false)
      get article.path
      expect(response.body).not_to include("opini-comment-guidelines")
    end
  end
end
