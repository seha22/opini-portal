require "rails_helper"

RSpec.describe "Opini following" do
  let(:reader) { create(:user) }

  before { FeatureFlag.enable(:opini_home) }

  after { FeatureFlag.remove(:opini_home) }

  def doc
    Nokogiri::HTML(response.body)
  end

  def story_paths
    doc.css("main .opini-card__link").pluck("href")
  end

  it "requires sign in and keeps the account link out of the public menu" do
    get "/"
    expect(doc.at_css("a[href='/mengikuti']")).to be_nil

    get "/mengikuti"
    expect(response).to redirect_to(new_magic_link_path)

    sign_in reader
    get "/mengikuti"
    expect(response).to have_http_status(:ok)
    expect(doc.at_css("#crayons-header__menu__dropdown__list a[href='/mengikuti']")).to be_present
    expect(doc.at_css("main h1").text).to eq(I18n.t("views.opini.discovery.following"))
    expect(doc.at_css("main a[href='/topik']")).to be_present
  end

  it "combines followed authors, channels and topics without duplicates, newest first" do
    writer = create(:user)
    channel = create(:tag, name: "teknologi")
    topic = create(:tag, name: "ruangkota")
    hidden_tag = create(:tag, name: "tertutup")
    reader.follow(writer)
    reader.follow(channel)
    reader.follow(topic)
    reader.follow(hidden_tag).update!(explicit_points: -1)

    from_author = create(:article, :past, user: writer, past_published_at: 3.days.ago)
    from_channel = create(:article, :past, tags: channel.name, past_published_at: 2.days.ago)
    from_topic = create(:article, :past, tags: topic.name, past_published_at: 1.day.ago)
    from_all = create(:article, :past, user: writer, tags: "teknologi, ruangkota", past_published_at: 1.hour.ago)
    create(:article, :past, tags: hidden_tag.name)
    create(:article, :past, user: writer, tags: "ruangkota, tertutup")
    create(:article, :past, tags: topic.name, archived: true)
    create(:unpublished_article, user: writer)

    sign_in reader
    get "/mengikuti"

    expect(story_paths).to eq([from_all, from_topic, from_channel, from_author].map(&:path))
    expect(response.headers["Cache-Control"]).to include("no-store")
    expect(response.headers["Surrogate-Control"]).to be_nil
  end

  it "keeps the private feed paginated in publication order" do
    stub_const("Opini::Home::PER_PAGE", 2)
    writer = create(:user)
    reader.follow(writer)
    oldest, middle, newest = [3.days, 2.days, 1.day].map do |age|
      create(:article, :past, user: writer, past_published_at: age.ago)
    end

    sign_in reader
    get "/mengikuti"
    expect(story_paths).to eq([newest.path, middle.path])
    expect(doc.at_css("main a[rel='next'][data-no-instant]")["href"]).to eq("/mengikuti?page=2")

    get "/mengikuti", params: { page: 2 }
    expect(story_paths).to eq([oldest.path])
    expect(doc.at_css("main a[rel='prev'][data-no-instant]")["href"]).to eq("/mengikuti")
  end

  it "reflects changes to follows and keeps one account's feed out of another account's response" do
    other_reader = create(:user)
    first = create(:article, :past)
    second = create(:article, :past)
    reader.follow(first.user)
    other_reader.follow(second.user)

    sign_in reader
    get "/mengikuti"
    expect(story_paths).to eq([first.path])

    reader.stop_following(first.user)
    get "/mengikuti"
    expect(story_paths).to be_empty

    sign_in other_reader
    get "/mengikuti"
    expect(story_paths).to eq([second.path])
  end
end
