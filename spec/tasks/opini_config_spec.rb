require "rails_helper"

RSpec.describe "Opini config tasks", type: :task do
  def run(name, *args)
    task = Rake::Task["opini:config:#{name}"]
    task.reenable
    task.invoke(*args)
  end

  after { Settings::Opini.clear_cache }

  it "reports the effective defaults without saving them" do
    expect { run(:status) }.to output(/primary_channels.*opini.*budaya.*ranking_widgets_min_articles.*30/m).to_stdout
    expect(Settings::Opini.where(var: Settings::Opini.keys)).to be_empty
  end

  it "persists a change once and reports the saved value" do
    expect { run(:set, "ranking_widgets_min_articles", "45") }.to output(/45/).to_stdout
    expect { run(:set, "ranking_widgets_min_articles", "45") }.to output(/tidak ada perubahan/).to_stdout
    expect(Settings::Opini.ranking_widgets_min_articles).to eq(45)
    expect { run(:status) }.to output(/ranking_widgets_min_articles.*45/).to_stdout
  end

  it "rejects unknown channel slugs without saving" do
    expect do
      run(:set, "primary_channels", "opini,nasional,ekonomi,teknologi,humaniora,tidak-resmi")
    end.to raise_error(SystemExit)
      .and output(/kanal resmi/).to_stderr
    expect(Settings::Opini.primary_channels).to eq(%w[opini nasional ekonomi teknologi humaniora budaya])
  end

  it "sets and reports tag lists (OD-19), and rejects bad slugs" do
    expect { run(:set, "story_tags", "Pemilu", "banjir") }.to output(/story_tags disimpan: pemilu, banjir/).to_stdout
    expect(Settings::Opini.story_tags).to eq(%w[pemilu banjir])
    expect { run(:status) }.to output(/story_tags = pemilu, banjir.*liputan_tags = \n.*topic_tags = /m).to_stdout
    expect { run(:set, "liputan_tags", "bad_slug") }.to raise_error(SystemExit).and output(/tidak valid/).to_stderr
  end

  it "accepts a list of slugs passed as separate rake arguments" do
    channels = %w[hiburan nasional ekonomi teknologi humaniora budaya]

    expect { run(:set, "primary_channels", *channels) }.to output(/primary_channels disimpan: hiburan/).to_stdout
    expect(Settings::Opini.primary_channels).to eq(channels)
  end

  it "stores video_urls with one URL per line (titles may contain commas)" do
    expect { run(:set, "video_urls", "https://youtu.be/dQw4w9WgXcQ | A, B") }
      .to output(/video_urls disimpan/).to_stdout
    expect(Settings::Opini.video_urls).to eq(["https://www.youtube.com/watch?v=dQw4w9WgXcQ | A, B"])
  end
end
