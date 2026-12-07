require "rails_helper"

# Fork Opini Portal (F5b): moderator kanal resmi boleh hide/unhide komentar dan kunci/buka kunci diskusi.
RSpec.describe "Opini channel moderation" do
  let(:channel) { Opini::Setup::CHANNELS.first[:slug] }
  let(:other_channel) { Opini::Setup::CHANNELS.last[:slug] }
  let(:author) { create(:user) }
  let(:article) { create(:article, user: author, tags: "#{channel}, topik") }
  let(:commenter) { create(:user) }
  let!(:comment) { create(:comment, commentable: article, user: commenter) }
  let(:flag) { Opini::ChannelModeration::FLAG }

  before do
    Rails.cache.clear
    # `let!(:comment)` sudah membuat tag kanal pertama lewat artikel; pakai find_or_create.
    Opini::Setup::CHANNELS.each { |c| Tag.find_by(name: c[:slug]) || create(:tag, name: c[:slug], supported: true) }
    FeatureFlag.enable(flag)
  end

  after { FeatureFlag.remove(flag) if FeatureFlag.exist?(flag) }

  def tag_moderator_for(name)
    user = create(:user, :trusted)
    user.add_role(:tag_moderator, Tag.find_by(name: name))
    user
  end

  def json_headers
    { HTTP_ACCEPT: "application/json" }
  end

  describe "hide / unhide comments" do
    it "lets a moderator of the article's channel hide and unhide" do
      sign_in tag_moderator_for(channel)
      patch "/comments/#{comment.id}/hide", headers: json_headers
      expect(response).to have_http_status(:ok)
      expect(comment.reload.hidden_by_commentable_user).to be(true)

      patch "/comments/#{comment.id}/unhide", headers: json_headers
      expect(response).to have_http_status(:ok)
      expect(comment.reload.hidden_by_commentable_user).to be(false)
    end

    it "refuses a moderator of another channel" do
      sign_in tag_moderator_for(other_channel)
      expect do
        patch "/comments/#{comment.id}/hide", headers: json_headers
      end.to raise_error(Pundit::NotAuthorizedError)
      expect(comment.reload.hidden_by_commentable_user).to be(false)
    end

    it "refuses a plain trusted user" do
      sign_in create(:user, :trusted)
      expect do
        patch "/comments/#{comment.id}/hide", headers: json_headers
      end.to raise_error(Pundit::NotAuthorizedError)
    end

    it "refuses an unrelated regular user" do
      sign_in create(:user)
      expect do
        patch "/comments/#{comment.id}/hide", headers: json_headers
      end.to raise_error(Pundit::NotAuthorizedError)
    end

    it "keeps working for the article author" do
      sign_in author
      patch "/comments/#{comment.id}/hide", headers: json_headers
      expect(response).to have_http_status(:ok)
    end

    it "refuses a channel moderator when the flag is off (upstream behaviour)" do
      FeatureFlag.disable(flag)
      sign_in tag_moderator_for(channel)
      expect do
        patch "/comments/#{comment.id}/hide", headers: json_headers
      end.to raise_error(Pundit::NotAuthorizedError)
    end

    it "refuses when the article has no official channel" do
      plain = create(:article, user: author, tags: "topik")
      other_comment = create(:comment, commentable: plain, user: commenter)
      sign_in tag_moderator_for(channel)
      expect do
        patch "/comments/#{other_comment.id}/hide", headers: json_headers
      end.to raise_error(Pundit::NotAuthorizedError)
    end

    it "does not let a moderator hide a staff account's comment" do
      staff = create(:user, :admin)
      staff_comment = create(:comment, commentable: article, user: staff)
      allow_any_instance_of(Comment).to receive(:by_staff_account?).and_return(true) # rubocop:disable RSpec/AnyInstance
      sign_in tag_moderator_for(channel)
      expect do
        patch "/comments/#{staff_comment.id}/hide", headers: json_headers
      end.to raise_error(Pundit::NotAuthorizedError)
    end

    it "loses access right after the role is revoked" do
      moderator = tag_moderator_for(channel)
      sign_in moderator
      moderator.remove_role(:tag_moderator, Tag.find_by(name: channel))
      expect do
        patch "/comments/#{comment.id}/hide", headers: json_headers
      end.to raise_error(Pundit::NotAuthorizedError)
    end
  end

  describe "discussion lock" do
    let(:lock_params) { { discussion_lock: { article_id: article.id, reason: "Ricuh", notes: "catatan" } } }

    it "lets a channel moderator lock, then redirects to the article (not /manage)" do
      sign_in tag_moderator_for(channel)
      expect { post discussion_locks_path, params: lock_params }.to change(DiscussionLock, :count).by(1)
      expect(response).to redirect_to(article.path)
    end

    it "lets the locking channel moderator unlock and redirects to the article" do
      moderator = tag_moderator_for(channel)
      lock = create(:discussion_lock, article: article, locking_user: moderator)
      sign_in moderator
      expect { delete discussion_lock_path(lock.id) }.to change(DiscussionLock, :count).by(-1)
      expect(response).to redirect_to(article.path)
    end

    it "lets another moderator of the same channel unlock a lock made by the author" do
      lock = create(:discussion_lock, article: article, locking_user: author)
      sign_in tag_moderator_for(channel)
      expect { delete discussion_lock_path(lock.id) }.to change(DiscussionLock, :count).by(-1)
    end

    it "refuses a moderator of another channel" do
      sign_in tag_moderator_for(other_channel)
      expect { post discussion_locks_path, params: lock_params }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "refuses a plain trusted user" do
      sign_in create(:user, :trusted)
      expect { post discussion_locks_path, params: lock_params }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "refuses a channel moderator when the flag is off" do
      FeatureFlag.disable(flag)
      sign_in tag_moderator_for(channel)
      expect { post discussion_locks_path, params: lock_params }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "refuses articles without an official channel" do
      plain = create(:article, user: author, tags: "topik")
      sign_in tag_moderator_for(channel)
      expect do
        post discussion_locks_path, params: { discussion_lock: { article_id: plain.id, reason: "x" } }
      end.to raise_error(Pundit::NotAuthorizedError)
    end

    it "still redirects the author to /manage" do
      sign_in author
      post discussion_locks_path, params: lock_params
      expect(response).to redirect_to("#{article.path}/manage")
    end

    it "redirects to /manage for a scheduled article when the author locks it" do
      article.update_columns(published_at: 1.day.from_now)
      sign_in author
      post discussion_locks_path, params: lock_params
      expect(response).to redirect_to("#{article.path}/manage")
    end

    it "keeps the upstream redirect when the flag is off" do
      FeatureFlag.disable(flag)
      sign_in author
      post discussion_locks_path, params: lock_params
      expect(response).to redirect_to("#{article.path}/manage")
    end

    it "does not let the article author remove a lock created by a channel moderator" do
      lock = create(:discussion_lock, article: article, locking_user: tag_moderator_for(channel))
      sign_in author
      expect { delete discussion_lock_path(lock.id) }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "still redirects an admin to /manage" do
      sign_in create(:user, :admin)
      post discussion_locks_path, params: lock_params
      expect(response).to redirect_to("#{article.path}/manage")
    end
  end

  describe "moderation panel" do
    let(:panel_path) { "#{article.path}/actions_panel" }

    it "shows the lock link to a moderator of the same channel" do
      sign_in tag_moderator_for(channel)
      get panel_path
      expect(response.body).to include("#{article.path}/discussion_lock_confirm")
    end

    it "shows the unlock link when already locked" do
      create(:discussion_lock, article: article, locking_user: author)
      sign_in tag_moderator_for(channel)
      get panel_path
      expect(response.body).to include("#{article.path}/discussion_unlock_confirm")
      expect(response.body).not_to include("#{article.path}/discussion_lock_confirm")
    end

    it "does not show it to a moderator of another channel" do
      sign_in tag_moderator_for(other_channel)
      get panel_path
      expect(response.body).not_to include("discussion_lock_confirm")
      expect(response.body).not_to include("discussion_unlock_confirm")
    end

    it "does not show it to a plain trusted user" do
      sign_in create(:user, :trusted)
      get panel_path
      expect(response.body).not_to include("discussion_lock_confirm")
    end

    it "does not show it when the flag is off" do
      FeatureFlag.disable(flag)
      sign_in tag_moderator_for(channel)
      get panel_path
      expect(response.body).not_to include("discussion_lock_confirm")
    end
  end

  describe "confirm pages" do
    it "opens the lock confirmation for a channel moderator" do
      sign_in tag_moderator_for(channel)
      get "#{article.path}/discussion_lock_confirm"
      expect(response).to have_http_status(:ok)
    end

    it "refuses a moderator of another channel" do
      sign_in tag_moderator_for(other_channel)
      expect { get "#{article.path}/discussion_lock_confirm" }.to raise_error(Pundit::NotAuthorizedError)
    end
  end

  describe "comment menu markup" do
    it "tags the hide item with the official channels only while the flag is on" do
      get article.path
      expect(response.body).to include(%(data-channel-tags="#{channel}"))

      FeatureFlag.disable(flag)
      Rails.cache.clear
      get article.path
      expect(response.body).not_to include("data-channel-tags")
    end
  end
end
