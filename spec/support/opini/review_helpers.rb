# Fork Opini Portal (F7a): bantuan spec antrean tinjauan.
module OpiniReviewHelpers
  def opini_review_channel
    Opini::Setup::CHANNELS.first[:slug]
  end

  def opini_create_channels!
    Opini::Setup::CHANNELS.each do |c|
      Tag.find_by(name: c[:slug]) || create(:tag, name: c[:slug], supported: true)
    end
  end

  def opini_enable_review!
    FeatureFlag.enable(Opini::Review::FLAG)
  end

  def opini_remove_review_flag!
    FeatureFlag.remove(Opini::Review::FLAG) if FeatureFlag.exist?(Opini::Review::FLAG)
  end

  # Artikel penulis baru yang sedang menunggu tinjauan, lewat gerbang sungguhan.
  def opini_submitted_article(author, **attrs)
    article = Article.create!({ user: author, title: "Opini #{SecureRandom.hex(4)}", body_markdown: "Isi opini.",
                                tag_list: "#{opini_review_channel}, topik", published: true }.merge(attrs))
    raise "artikel tidak ditahan gerbang" if article.reload.published

    article
  end

  def opini_channel_moderator(channel = opini_review_channel)
    create(:user).tap { |user| user.add_role(:tag_moderator, Tag.find_by(name: channel)) }
  end

  def opini_valid_note
    "Mohon tambahkan sumber data untuk paragraf kedua."
  end
end

RSpec.configure do |config|
  config.include OpiniReviewHelpers
end
