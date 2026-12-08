require "rails_helper"

RSpec.describe "Opini kinds tasks", type: :task do
  let(:flag) { :opini_article_kinds }

  def run(name)
    task = Rake::Task["opini:kinds:#{name}"]
    task.reenable
    task.invoke
  end

  after { FeatureFlag.remove(flag) if FeatureFlag.exist?(flag) }

  it "reports the absent flag at setup without creating it" do
    io = StringIO.new
    Opini::Setup.call(io: io)
    expect(io.string).to include("flag opini_article_kinds: mati (belum dibuat)")
    expect(FeatureFlag.exist?(flag)).to be(false)
  end

  it "enables, reports, and disables the flag" do
    expect { run(:enable) }.to output(/opini_article_kinds.*nyala/).to_stdout
    expect(FeatureFlag.enabled?(flag)).to be(true)
    expect { run(:status) }.to output(/opini_article_kinds.*nyala/).to_stdout
    expect { run(:disable) }.to output(/opini_article_kinds.*mati/).to_stdout
    expect(FeatureFlag.enabled?(flag)).to be(false)
  end
end
