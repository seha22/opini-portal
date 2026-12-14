require "rails_helper"

# Fork Opini Portal (OD-19 Fase 2): parsing ketat daftar video YouTube yang diisi admin.
RSpec.describe Opini::Videos do
  let(:id1) { "dQw4w9WgXcQ" }
  let(:id2) { "abcDEF_-123" }
  let(:long_title) { "b" * 150 }

  describe ".parse" do
    it "canonicalizes the supported URL shapes" do
      input = <<~TEXT
        https://www.youtube.com/watch?v=#{id1}&t=10s | Satu
        https://youtu.be/#{id2}?si=xyz
        https://m.youtube.com/shorts/aaaaaaaaaaa | Pendek
        https://www.youtube-nocookie.com/embed/bbbbbbbbbbb
        https://youtube.com/embed/ccccccccccc
      TEXT
      expect(described_class.parse(input)).to eq(
        [
          "https://www.youtube.com/watch?v=#{id1} | Satu",
          "https://www.youtube.com/watch?v=#{id2}",
          "https://www.youtube.com/shorts/aaaaaaaaaaa | Pendek",
          "https://www.youtube.com/watch?v=bbbbbbbbbbb",
          "https://www.youtube.com/watch?v=ccccccccccc",
        ],
      )
    end

    it "ignores blank lines, drops duplicate ids (first wins) and accepts an empty input" do
      input = "\nhttps://youtu.be/#{id1} | A\n\nhttps://www.youtube.com/watch?v=#{id1} | B\n"
      expect(described_class.parse(input)).to eq(["https://www.youtube.com/watch?v=#{id1} | A"])
      expect(described_class.parse("  \n ")).to eq([])
      expect(described_class.parse(nil)).to eq([])
    end

    it "keeps commas in titles" do
      expect(described_class.parse("https://youtu.be/#{id1} | Halo, dunia; ya")).to eq(
        ["https://www.youtube.com/watch?v=#{id1} | Halo, dunia; ya"],
      )
    end

    [
      "https://evil.com/watch?v=dQw4w9WgXcQ",
      "https://www.youtube.com.evil.com/watch?v=dQw4w9WgXcQ",
      "https://evilyoutube.com/watch?v=dQw4w9WgXcQ",
      "https://user@www.youtube.com/watch?v=dQw4w9WgXcQ",
      "https://www.youtube.com:8443/watch?v=dQw4w9WgXcQ",
      "javascript:alert(1)",
      "ftp://www.youtube.com/watch?v=dQw4w9WgXcQ",
      "https://www.youtube.com/watch?v=short",
      "https://www.youtube.com/watch?v=dQw4w9WgXcQxx",
      "https://www.youtube.com/watch?v=dQw4w9WgX<>",
      "https://www.youtube.com/watch",
      "https://www.youtube.com/playlist?list=PLabcdefghijk",
      "https://youtu.be/",
      "https://youtu.be/dQw4w9WgXcQ/extra",
      "https://www.youtube-nocookie.com/watch?v=dQw4w9WgXcQ",
      "https://www.youtube.com/shorts/dQw4w9WgXc",
      "bukan url",
    ].each do |bad|
      it "rejects #{bad.inspect}" do
        expect { described_class.parse(bad) }.to raise_error(ArgumentError, /video_urls/)
      end
    end

    it "rejects titles that are too long or contain control characters" do
      expect { described_class.parse("https://youtu.be/#{id1} | #{'a' * 101}") }
        .to raise_error(ArgumentError, /100/)
      expect { described_class.parse("https://youtu.be/#{id1} | a\u0007b") }
        .to raise_error(ArgumentError, /karakter kontrol/)
      expect(described_class.parse("https://youtu.be/#{id1} | #{'a' * 100}").size).to eq(1)
    end

    it "allows at most 8 videos" do
      lines = Array.new(9) { |i| "https://youtu.be/abcdefghi#{i}#{i}" }
      expect(described_class.parse(lines.first(8).join("\n")).size).to eq(8)
      expect { described_class.parse(lines.join("\n")) }.to raise_error(ArgumentError, /8/)
    end

    it "names the offending line in the message" do
      expect { described_class.parse("https://youtu.be/#{id1}\nhttps://evil.com/x") }
        .to raise_error(ArgumentError, /baris 2/)
    end
  end

  describe ".entries" do
    it "builds id, vertical flag and title from stored values, skipping invalid ones" do
      stored = ["https://www.youtube.com/watch?v=#{id1} | Satu", "https://www.youtube.com/shorts/#{id2}",
                "https://evil.com/x", "https://www.youtube.com/watch?v=aaaaaaaaaaa | #{long_title}"]
      entries = described_class.entries(stored)
      expect(entries.map { |e| [e.id, e.vertical, e.title] }).to eq(
        [[id1, false, "Satu"], [id2, true, nil]],
      )
      expect(entries.first.watch_url).to eq("https://www.youtube.com/watch?v=#{id1}")
      expect(entries.first.thumbnail_url).to eq("https://img.youtube.com/vi/#{id1}/hqdefault.jpg")
    end
  end
end
