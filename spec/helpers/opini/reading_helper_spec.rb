require "rails_helper"

# Sprint 1B: alt gambar kosong di body artikel diisi saat render (isi database tidak diubah).
RSpec.describe Opini::ReadingHelper do
  describe "#opini_fill_image_alts" do
    let(:title) { "Judul Tulisan" }

    def fill(html, article_title = title)
      helper.opini_fill_image_alts(html, article_title)
    end

    def imgs(html)
      Nokogiri::HTML.fragment(html).css("img")
    end

    it "returns the html untouched (same object) when there is no img" do
      html = "<p>Teks tanpa gambar</p>"
      expect(fill(html)).to equal(html)
    end

    it "returns nil/blank input as is" do
      expect(fill(nil)).to be_nil
      expect(fill("")).to eq("")
    end

    it "fills an empty alt with the article title" do
      expect(imgs(fill('<p><img src="/a.png" alt=""></p>')).first["alt"]).to eq(title)
    end

    it "fills a missing alt attribute with the article title" do
      expect(imgs(fill('<p><img src="/a.png"></p>')).first["alt"]).to eq(title)
    end

    it "fills a blank (whitespace) alt" do
      expect(imgs(fill('<p><img src="/a.png" alt="   "></p>')).first["alt"]).to eq(title)
    end

    it "uses the nearest figcaption when the image is inside a figure" do
      html = '<figure><img src="/a.png" alt=""><figcaption> Suasana  rapat <em>warga</em> </figcaption></figure>'
      expect(imgs(fill(html)).first["alt"]).to eq("Suasana rapat warga")
    end

    it "falls back to the title when the figure has no figcaption" do
      expect(imgs(fill('<figure><img src="/a.png" alt=""></figure>')).first["alt"]).to eq(title)
    end

    it "does not overwrite an existing alt" do
      html = '<p><img src="/a.png" alt="Foto sungai"></p><p><img src="/b.png" alt=""></p>'
      result = imgs(fill(html))
      expect(result.pluck("alt")).to eq(["Foto sungai", title])
    end

    it "keeps the html unchanged when every image already has an alt" do
      html = '<p><img src="/a.png" alt="Foto sungai"></p>'
      expect(fill(html)).to equal(html)
    end

    it "truncates a very long figcaption" do
      long = "kata " * 80
      html = %(<figure><img src="/a.png" alt=""><figcaption>#{long}</figcaption></figure>)
      expect(imgs(fill(html)).first["alt"].length).to be <= 125
    end

    it "escapes quotes and tags in the title (no attribute break out, no script)" do
      evil = %(Judul "berbahaya" <script>alert(1)</script> & 'lagi')
      result = fill('<p><img src="/a.png" alt=""></p>', evil)
      fragment = Nokogiri::HTML.fragment(result)
      expect(fragment.css("script")).to be_empty
      expect(fragment.css("img").first["alt"]).to eq(evil)
      expect(result).not_to include("<script>")
    end

    it "does not touch other markup or attributes" do
      html = '<p>Halo <a href="/x">tautan</a></p><p><img src="/a.png" alt="" class="c" width="10"></p>'
      img = imgs(fill(html)).first
      expect(img["src"]).to eq("/a.png")
      expect(img["class"]).to eq("c")
      expect(img["width"]).to eq("10")
    end

    it "falls back to a generic alt when the title is blank" do
      expect(imgs(fill('<p><img src="/a.png" alt=""></p>', "")).first["alt"]).to eq("")
    end
  end
end
