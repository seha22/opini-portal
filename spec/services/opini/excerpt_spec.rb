require "rails_helper"

RSpec.describe Opini::Excerpt do
  def article_double(description: nil, html: "")
    Struct.new(:description, :processed_html).new(description, html)
  end

  it "uses the description when present, stripped of HTML and entities" do
    article = article_double(description: "  Ringkasan <b>tegas</b> &amp; singkat.\n ")
    expect(described_class.for(article)).to eq("Ringkasan tegas & singkat.")
  end

  it "falls back to the first paragraphs of the body when the description is blank" do
    html = "<h2>Judul</h2><p>Paragraf <em>pertama</em> ada di sini.</p><pre>kode</pre><p>Kedua.</p>"
    expect(described_class.for(article_double(html: html))).to eq("Paragraf pertama ada di sini. Kedua.")
  end

  it "never leaks script content or tags from the body" do
    html = "<p>Aman<script>alert(1)</script> teks</p><p><img src=x onerror=alert(2)></p>"
    result = described_class.for(article_double(html: html))
    expect(result).not_to include("<", "alert")
    expect(result).to include("Aman")
  end

  it "truncates on a word boundary with an ellipsis" do
    result = described_class.for(article_double(description: "kata " * 100), length: 40)
    expect(result.length).to be <= 40
    expect(result).to end_with("…")
    expect(result).not_to match(/\s…\z/)
  end

  it "returns an empty string when nothing is available" do
    expect(described_class.for(article_double)).to eq("")
    expect(described_class.for(article_double(html: nil))).to eq("")
  end
end
