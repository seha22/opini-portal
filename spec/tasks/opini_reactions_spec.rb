require "rails_helper"

# Fork Opini Portal (F9): task operasional reaksi bermakna.
RSpec.describe "Opini reactions tasks", type: :task do
  def run(name)
    task = Rake::Task["opini:reactions:#{name}"]
    task.reenable
    task.invoke
  end

  after { FeatureFlag.remove(Opini::Reactions::FLAG) if FeatureFlag.exist?(Opini::Reactions::FLAG) }

  it "enables and disables the flag" do
    expect { run(:enable) }.to output(/opini_reactions.*nyala/).to_stdout
    expect(FeatureFlag.enabled?(Opini::Reactions::FLAG)).to be(true)

    expect { run(:disable) }.to output(/opini_reactions.*mati/).to_stdout
    expect(FeatureFlag.enabled?(Opini::Reactions::FLAG)).to be(false)
  end

  it "prints the status with the label mapping" do
    I18n.with_locale(:id) do
      expect { run(:status) }.to output(/flag opini_reactions: mati.*like=Bermanfaat.*Nilai Tertinggi/m).to_stdout
    end
  end

  it "is only reported, never enabled, by opini:setup" do
    io = StringIO.new
    Opini::Setup.call(io: io)
    expect(io.string).to include("flag opini_reactions: mati")
    expect(FeatureFlag.enabled?(Opini::Reactions::FLAG)).to be(false)
    expect(FeatureFlag.exist?(Opini::Reactions::FLAG)).to be(false)
  end
end
