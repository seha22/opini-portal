require "rails_helper"

RSpec.describe Opini::ArticleEditorFields do
  let(:channel) { Opini::Channels.slugs.first }
  let(:user) { create(:user) }

  def stub_flag(enabled)
    allow(FeatureFlag).to receive(:enabled?).and_call_original
    allow(FeatureFlag).to receive(:enabled?).with(:opini_editor).and_return(enabled)
  end

  # Gaya editor v2: tanpa front matter, atribut diisi langsung setelah build
  # (title/published pada pabrik bersifat transient dan front matter-nya akan menimpa atribut).
  def build_article(published: true, **attrs)
    article = build(:article, user: user, body_markdown: "Isi tulisan uji yang cukup.",
                              with_main_image: false, with_tags: false)
    article.assign_attributes({ title: "Judul uji #{SecureRandom.hex(3)}", published: published }.merge(attrs))
    article
  end

  def create_article(published: true, **attrs)
    build_article(published: published, **attrs).tap(&:save!)
  end

  describe "main_image_caption and curator_note" do
    before { stub_flag(false) }

    it "stores plain text with HTML removed and whitespace squished" do
      article = create_article(main_image_caption: "  <b>Foto:</b>  Budi\n / <script>alert(1)</script>Antara ")
      expect(article.reload.main_image_caption).to eq("Foto: Budi / Antara")
    end

    it "turns a blank caption into nil" do
      expect(create_article(main_image_caption: "   ").reload.main_image_caption).to be_nil
    end

    it "rejects a caption longer than 200 characters" do
      article = build_article(main_image_caption: "a" * 201)
      expect(article).not_to be_valid
      expect(article.errors[:base].join).to include("200")
    end

    it "accepts a caption of exactly 200 characters" do
      expect(build_article(main_image_caption: "a" * 200)).to be_valid
    end

    it "keeps line breaks in the curator note but strips HTML, and limits it to 500 characters" do
      article = create_article(curator_note: "Baris satu\n\n\n\nBaris <i>dua</i>")
      expect(article.reload.curator_note).to eq("Baris satu\n\nBaris dua")
      expect(build_article(curator_note: "a" * 501)).not_to be_valid
    end
  end

  describe "lead (description) length" do
    it "is only enforced while the opini_editor flag is on" do
      stub_flag(false)
      expect(build_article(description: "a" * 250)).to be_valid
      stub_flag(true)
      article = build_article(description: "a" * 250, tag_list: channel)
      expect(article).not_to be_valid
      expect(article.errors[:base].join).to include("200")
    end
  end

  describe "main channel requirement" do
    context "when the flag is off" do
      before { stub_flag(false) }

      it "publishes without a channel" do
        expect(build_article(tag_list: "komunitas")).to be_valid
      end
    end

    context "when the flag is on" do
      before { stub_flag(true) }

      it "rejects publishing a new article without a channel, with an Indonesian message" do
        article = build_article(tag_list: "komunitas")
        expect(article).not_to be_valid
        expect(article.errors[:base]).to include(I18n.t("views.opini.editor.errors.channel_required"))
      end

      it "allows publishing with a channel tag" do
        expect(build_article(tag_list: "komunitas, #{channel}")).to be_valid
      end

      it "allows an unpublished draft without a channel" do
        expect(build_article(published: false, tag_list: "komunitas")).to be_valid
      end

      it "does not break an old published article that is saved without touching tags or status" do
        stub_flag(false)
        article = create_article(tag_list: "komunitas")
        stub_flag(true)
        article = Article.find(article.id)
        article.title = "Judul baru yang disunting"
        expect(article).to be_valid
      end

      it "does not force a channel on an old published article that never had one when its tags change" do
        stub_flag(false)
        article = create_article(tag_list: "komunitas")
        stub_flag(true)
        article = Article.find(article.id)
        article.tag_list = "lain"
        expect(article).to be_valid
      end

      it "rejects removing the channel from a published article that had one" do
        stub_flag(false)
        article = create_article(tag_list: "#{channel}, komunitas")
        stub_flag(true)
        article = Article.find(article.id)
        article.tag_list = "komunitas"
        expect(article).not_to be_valid
      end

      it "lets a moderator's committed tag removal through (TagAdjustment uses update!)" do
        stub_flag(false)
        article = create_article(tag_list: "#{channel}, komunitas")
        adjustment = build(:tag_adjustment, article: article, user: create(:user), tag_name: channel,
                                            tag: Tag.find_by(name: channel) || create(:tag, name: channel),
                                            adjustment_type: "removal", status: "committed")
        adjustment.save!(validate: false) # hak moderator tag tidak relevan di sini
        stub_flag(true)
        article = Article.find(article.id)
        article.tag_list = "komunitas"
        expect(article).to be_valid
      end

      it "skips the new-column checks on articles loaded without those columns" do
        article = create_article(tag_list: channel)
        partial = Article.select(:id, :title).find(article.id)
        expect(partial.__send__(:opini_columns_loaded?)).to be(false)
        expect { partial.__send__(:opini_normalize_editor_fields) }.not_to raise_error
        expect { partial.__send__(:opini_validate_editor_fields) }.not_to raise_error
      end

      it "requires a channel when a draft is being published" do
        stub_flag(false)
        article = create_article(published: false, tag_list: "komunitas")
        stub_flag(true)
        article = Article.find(article.id)
        article.published = true
        expect(article).not_to be_valid
        article.tag_list = "#{channel}, komunitas"
        expect(article).to be_valid
      end

      it "does not apply to status posts" do
        status = build(:article, user: user, type_of: "status", title: "Boost https://example.com/x",
                                 body_markdown: nil, with_main_image: false, with_tags: false)
        status.published = true
        status.validate
        expect(status.errors[:base]).not_to include(I18n.t("views.opini.editor.errors.channel_required"))
      end
    end
  end
end
