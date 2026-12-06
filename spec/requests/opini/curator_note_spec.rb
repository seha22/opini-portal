require "rails_helper"

RSpec.describe "Opini curator note in the moderator panel" do
  let(:channel) { Opini::Setup::CHANNELS.first[:slug] }
  let(:other_channel) { Opini::Setup::CHANNELS.last[:slug] }
  let(:note) { "Rahasia untuk kurator: sumber data menyusul." }
  let(:author) { create(:user) }
  let(:article) { create(:article, user: author, tags: "#{channel}, topik", score: 10) }
  let(:panel_path) { "#{article.path}/actions_panel" }
  let(:tag) { Tag.find_by(name: channel) }

  before do
    Rails.cache.clear
    Opini::Setup::CHANNELS.each { |c| create(:tag, name: c[:slug], supported: true) }
    article.update_columns(curator_note: note)
  end

  def tag_moderator_for(name)
    user = create(:user, :trusted)
    user.add_role(:tag_moderator, Tag.find_by(name: name))
    user
  end

  context "when the viewer may read it" do
    it "shows it to an admin" do
      sign_in create(:user, :admin)
      get panel_path
      expect(response.body).to include(note)
    end

    it "shows it to a super moderator" do
      sign_in create(:user, :super_moderator)
      get panel_path
      expect(response.body).to include(note)
    end

    it "shows the same note on the standalone moderation page" do
      sign_in create(:user, :super_moderator)
      get "#{article.path}/mod"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(note)
    end

    it "keeps the note in the admin article detail" do
      sign_in create(:user, :admin)
      get admin_article_path(article)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(note)
    end

    it "shows it to a tag moderator of the article's channel" do
      sign_in tag_moderator_for(channel)
      get panel_path
      expect(response.body).to include(note)
    end

    it "renders the note HTML-escaped" do
      article.update_columns(curator_note: "<script>alert(1)</script>")
      sign_in create(:user, :admin)
      get panel_path
      expect(response.body).not_to include("<script>alert(1)</script>")
      expect(response.body).to include("&lt;script&gt;alert(1)&lt;/script&gt;")
    end

    it "keeps the response private when another viewer opens the same panel" do
      sign_in create(:user, :super_moderator)
      get panel_path
      expect(response.body).to include(note)
      expect(response.headers["Cache-Control"]).to include("no-store")
      expect(response.headers["Surrogate-Control"]).to be_nil

      sign_out :user
      sign_in create(:user, :trusted)
      get panel_path
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include(note)
    end
  end

  context "when the viewer may not read it" do
    it "hides it from a tag moderator of another channel" do
      sign_in tag_moderator_for(other_channel)
      get panel_path
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include(note)
    end

    it "hides it from a tag moderator whose tag is not a channel on the article" do
      article # tag "topik" dibuat bersama artikel
      sign_in tag_moderator_for("topik")
      get panel_path
      expect(response.body).not_to include(note)
    end

    it "hides it from a plain trusted user" do
      sign_in create(:user, :trusted)
      get panel_path
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include(note)
    end

    it "does not serve the panel to another author or an anonymous visitor" do
      sign_in create(:user)
      expect { get panel_path }.to raise_error(Pundit::NotAuthorizedError)
      sign_out :user
      expect { get panel_path }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "does not show it to the article's own author, even when an admin" do
      author.add_role(:admin)
      sign_in author
      get panel_path
      expect(response.body).not_to include(note)
    end

    it "hides it from a suspended tag moderator" do
      user = tag_moderator_for(channel)
      user.add_role(:suspended)
      expect(Opini::Moderation.curator_note_for(article, user)).to be_nil
    end
  end

  describe "public surfaces" do
    before do
      article.update_columns(published: true)
      allow(FeatureFlag).to receive(:enabled?).and_call_original
    end

    it "never leaks into the article page, profile, feed, or public APIs" do
      [article.path, "/#{author.username}", "/", "/api/articles/#{article.id}", "/api/articles",
       "/api/articles/latest", "/feed", "/t/#{channel}"].each do |path|
        get path
        expect(response).to have_http_status(:ok), "permintaan gagal di #{path}"
        expect(response.body).not_to include(note), "catatan bocor di #{path}"
      end
    end

    it "does not leak while the Opini article, profile and home flags are on" do
      %i[opini_article opini_profile opini_home opini_editor].each do |flag|
        allow(FeatureFlag).to receive(:enabled?).with(flag).and_return(true)
      end
      [article.path, "/#{author.username}", "/"].each do |path|
        get path
        expect(response).to have_http_status(:ok), "permintaan gagal di #{path}"
        expect(response.body).not_to include(note), "catatan bocor di #{path}"
      end
    end
  end

  describe Opini::Moderation do
    it "returns nil when the article has no note" do
      article.update_columns(curator_note: nil)
      expect(described_class.curator_note_for(article, create(:user, :admin))).to be_nil
    end

    it "returns nil for a missing user or article" do
      expect(described_class.curator_note_for(article, nil)).to be_nil
      expect(described_class.curator_note_for(nil, create(:user, :admin))).to be_nil
    end
  end
end
