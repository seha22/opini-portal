require "rails_helper"

RSpec.describe "Opini demo task", sidekiq: :fake, type: :task do
  after { FeatureFlag.remove(:opini_article_kinds) if FeatureFlag.exist?(:opini_article_kinds) }

  it "publishes demo articles when article kinds are enabled" do
    allow(Rails.env).to receive(:development?).and_return(true)
    create(:user, registered: true)
    Opini::Channels.slugs.each { |slug| create(:tag, name: slug) }
    FeatureFlag.enable(:opini_article_kinds)

    task = Rake::Task["opini:demo"]
    task.reenable

    expect { task.invoke }.to change { Article.where(title: "Menimbang Kembali Sekolah Lima Hari").count }.from(0).to(1)
    expect(Article.find_by!(title: "Menimbang Kembali Sekolah Lima Hari").opini_kind).to eq("opini")
  end
end
