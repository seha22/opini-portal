require "rails_helper"

RSpec.describe Opini::UiuxFixes, type: :service do
  let(:banner) { described_class::DRAFT_BANNER }
  let(:marker) { Opini::Setup::MANAGED_MARKER }
  let(:io) { StringIO.new }

  def run(**opts)
    io.truncate(0)
    io.rewind
    described_class.call(io: io, **opts)
  end

  it "prepares a public Kriteria Kurasi page if article kinds are enabled without curation setup" do
    allow(FeatureFlag).to receive(:enabled?).with(:opini_article_kinds).and_return(true)

    run(dry_run: true)
    expect(Page.exists?(slug: "kriteria-kurasi")).to be(false)

    run
    page = Page.find_by!(slug: "kriteria-kurasi")
    expect(page.path).to eq("/kriteria-kurasi")
    expect(page.processed_html).to include("Jenis tulisan", "Fakta", "Fiksi", "Kriteria Kurasi")
    expect(run).to eq(0)
  end

  it "updates only the old writing instruction on the top-level Program Topik page" do
    intro = "## Cara Ikut Topik Pilihan\n- Buka tombol **Tulis tentang topik ini** di beranda; " \
            "editor akan terisi tag topik.\n"
    body = "#{intro}- Catatan redaksi.\n"
    page = create(:page, slug: "program-topik", body_markdown: body, is_top_level_path: true, template: "contained")
    create(:navigation_link, name: "Program Topik", url: "/program-topik", section: :other)

    expect(run(dry_run: true)).to eq(1)
    expect(io.string).to include("update_program_topic_instructions: page program-topik akan diubah")
    expect(page.reload.body_markdown).to eq(body)

    expect(run).to eq(1)
    expect(page.reload.body_markdown).to eq(
      "## Cara Ikut Topik Pilihan\n- Buka **Tulis tentang topik ini** pada Topik Pilihan di beranda. " \
      "Tag topik sudah terisi di editor.\n- Catatan redaksi.\n",
    )
    expect(run).to eq(0)
  end

  describe "strip_draft_banners" do
    def make_page(slug, body)
      create(:page, slug: slug, title: "Judul #{slug}", body_markdown: body, is_top_level_path: true,
                    template: "contained")
    end

    it "removes only the banner line, keeping the rest, the marker, and re-rendering html" do
      page = make_page("about", "#{banner}\n\n## Tentang\n\nIsi **penting**.\n\n#{marker}\n")
      run
      page.reload
      expect(page.body_markdown).to eq("## Tentang\n\nIsi **penting**.\n\n#{marker}\n")
      expect(page.processed_html).not_to include("DRAFT")
      expect(page.processed_html).to include("Tentang")
    end

    it "tolerates trailing spaces and no blank line after the banner" do
      page = make_page("terms", "#{banner}  \nIsi.\n#{marker}\n")
      run
      expect(page.reload.body_markdown).to eq("Isi.\n#{marker}\n")
    end

    it "does not touch other text that mentions draft" do
      page = make_page("privacy", "Ini bukan DRAFT lagi.\n\n#{marker}\n")
      run
      expect(page.reload.body_markdown).to include("bukan DRAFT lagi")
      expect(io.string).to include("page privacy tidak ada perubahan")
    end

    it "is idempotent: the second run reports no change" do
      make_page("contact", "#{banner}\n\nIsi.\n\n#{marker}\n")
      run
      expect(run).to eq(0)
      expect(io.string).to include("tidak ada perubahan")
    end

    it "skips pages that do not exist" do
      run
      expect(io.string).to include("page about belum ada, dilewati")
    end

    it "dry-run reports without saving" do
      page = make_page("about", "#{banner}\n\nIsi.\n\n#{marker}\n")
      expect(run(dry_run: true)).to eq(1)
      expect(io.string).to include("page about akan diubah", "dry-run")
      expect(page.reload.body_markdown).to include(banner)
    end

    it "status reports pending work without saving" do
      page = make_page("about", "#{banner}\n\nIsi.\n")
      described_class.status(io: io)
      expect(io.string).to include("page about perlu diterapkan", "1 perubahan masih perlu diterapkan")
      expect(page.reload.body_markdown).to include(banner)
    end

    it "ignores pages of other subforems" do
      subforem = create(:subforem, domain: "uiux-#{SecureRandom.hex(3)}.test")
      other = create(:page, slug: "terms", title: "Lain", body_markdown: "#{banner}\n\nIsi.\n",
                            is_top_level_path: true, template: "contained", subforem_id: subforem.id)
      run
      expect(other.reload.body_markdown).to include(banner)
    end
  end

  describe ".remove_internal_note" do
    it "returns nil without the heading" do
      expect(described_class.remove_internal_note("## Lain\n\nIsi")).to be_nil
    end

    it "removes a section in the middle up to the next heading of equal or higher level" do
      md = "## A\n\nisi A\n\n---\n\n### Catatan Sebelum Menekan *Terbitkan*\n\n- gunakan 4 tag\n\n" \
           "#### Sub\n\nsubisi\n\n## B\n\nisi B\n"
      text, removed = described_class.remove_internal_note(md)
      expect(text).to eq("## A\n\nisi A\n\n## B\n\nisi B\n")
      expect(removed).to include("gunakan 4 tag", "subisi")
      expect(removed).to start_with("---")
    end

    it "removes a section at the end and trims trailing blank lines" do
      md = "## A\n\nisi A\n\n### Catatan Sebelum Menekan Terbitkan\n"
      expect(described_class.remove_internal_note(md).first).to eq("## A\n\nisi A\n")
      md2 = "## A\n\nisi A\n\n---\n\n## Catatan Sebelum Menekan **Terbitkan**\n\ncatatan\n\n\n"
      expect(described_class.remove_internal_note(md2).first).to eq("## A\n\nisi A\n")
    end

    it "accepts a plain heading without emphasis and level 1" do
      md = "intro\n\n# Catatan Sebelum Menekan Terbitkan\n\nx\n\n# Lanjut\n\ny"
      expect(described_class.remove_internal_note(md).first).to eq("intro\n\n# Lanjut\n\ny")
    end

    it "keeps a setext underline or front matter closing rule" do
      md = "Judul\n---\n\n### Catatan Sebelum Menekan Terbitkan\n\nx\n"
      expect(described_class.remove_internal_note(md).first).to eq("Judul\n---\n")
      fm = "---\ntitle: T\n---\n\n## Catatan Sebelum Menekan Terbitkan\n\nx\n\n## Isi\n\ny\n"
      expect(described_class.remove_internal_note(fm).first).to eq("---\ntitle: T\n---\n\n## Isi\n\ny\n")
    end

    it "ignores headings inside code fences" do
      md = "```\n## Catatan Sebelum Menekan\n```\n"
      expect(described_class.remove_internal_note(md)).to be_nil
    end
  end

  describe "strip_seha_internal_note" do
    let(:seha) { create(:user, username: "seha") }
    let(:slug_prefix) { described_class::SEHA_SLUG_PREFIX }
    let(:note) { "---\n\n### Catatan Sebelum Menekan *Terbitkan*\n\n- Gunakan 4 tag tanpa spasi.\n" }
    let(:front) { "---\ntitle: Penguatan Layanan Primer\npublished: true\ntags: kesehatan, opini\n---\n\n" }
    let(:body) { "#{front}## Bagian Satu\n\nIsi satu.\n\n#{note}\n## Bagian Dua\n\nIsi dua.\n" }
    let(:published_at) { Time.zone.parse("2026-12-01 10:00:00") }
    let(:edited_at) { Time.zone.parse("2026-12-02 11:00:00") }
    let!(:article) do
      create(:article, user: seha, published: true, body_markdown: body).tap do |a|
        a.update_columns(slug: "#{slug_prefix}-arah-16g9", published_at: published_at, edited_at: edited_at)
      end
    end
    let!(:other) do
      create(:article, user: seha, published: true,
                       body_markdown: "#{front.sub('Penguatan Layanan Primer', 'Tulisan lain')}## X\n\n" \
                                      "### Catatan Sebelum Menekan Terbitkan\n\nbiarkan\n")
    end

    it "removes only the note and preserves slug, dates, tags, and other articles" do
      run
      article.reload
      expect(article.body_markdown).to eq("#{front}## Bagian Satu\n\nIsi satu.\n\n## Bagian Dua\n\nIsi dua.\n")
      expect(article.processed_html).not_to include("Catatan Sebelum")
      expect(article.processed_html).to include("Isi dua")
      expect(article).to have_attributes(slug: "#{slug_prefix}-arah-16g9", published: true,
                                         published_at: published_at, edited_at: edited_at)
      expect(article.decorate.cached_tag_list_array).to match_array(%w[kesehatan opini])
      expect(other.reload.body_markdown).to include("Catatan Sebelum Menekan")
    end

    it "removes a note at the end of the article" do
      article.update_columns(body_markdown: "#{front}## Satu\n\nIsi.\n\n#{note}")
      run
      expect(article.reload.body_markdown).to eq("#{front}## Satu\n\nIsi.\n")
    end

    it "prints the full removed text on apply for auditing" do
      run
      expect(io.string).to include("Gunakan 4 tag tanpa spasi", "menghapus")
    end

    it "aborts and saves nothing when stale front matter would overwrite the tags" do
      article.update_columns(cached_tag_list: "kesehatan, lain")
      expect(run).to eq(0)
      expect(io.string).to include("GAGAL", "dibatalkan")
      expect(article.reload.body_markdown).to eq(body)
      expect(article.cached_tag_list).to eq("kesehatan, lain")
    end

    it "is idempotent" do
      run
      expect(run).to eq(0)
      expect(io.string).to include("#{slug_prefix}-arah-16g9 tidak ada perubahan")
    end

    it "dry-run prints the text to be removed and saves nothing" do
      expect(run(dry_run: true)).to eq(1)
      expect(io.string).to include("Gunakan 4 tag tanpa spasi", "akan diubah")
      expect(article.reload.body_markdown).to eq(body)
    end

    it "skips when the user or the article is missing, and ignores unpublished drafts" do
      article.update_columns(published: false)
      run
      expect(io.string).to include("artikel tidak ditemukan, dilewati")
      seha.update_columns(username: "bukanseha")
      run
      expect(io.string).to include("user seha tidak ada, dilewati")
    end

    it "does nothing when the heading is absent" do
      article.update_columns(body_markdown: "#{front}## Saja\n\nIsi.\n")
      run
      expect(io.string).to include("tidak ada perubahan")
      expect(article.reload.body_markdown).to eq("#{front}## Saja\n\nIsi.\n")
    end
  end

  describe "rename_pedoman_heading (UX5)" do
    let(:body) do
      "# Pedoman Komunitas & Komentar DikabarinAja\n\n## Etika Menulis\n\n- Santun.\n\n" \
        "Lihat [Pedoman Komunitas & Komentar](/code-of-conduct).\n"
    end
    let!(:page) do
      create(:page, slug: "code-of-conduct", title: "Pedoman Komunitas", body_markdown: body,
                    is_top_level_path: true, template: "contained")
    end

    it "changes only the heading line and re-renders the html" do
      expect(run).to eq(1)
      page.reload
      expect(page.body_markdown).to eq(body.sub("# Pedoman Komunitas & Komentar DikabarinAja",
                                                "# Pedoman Komunitas DikabarinAja"))
      expect(page.body_markdown).to include("Lihat [Pedoman Komunitas & Komentar](/code-of-conduct).")
      expect(page.processed_html).to include("Pedoman Komunitas DikabarinAja")
      expect(page.processed_html).not_to include("Komunitas &amp; Komentar DikabarinAja")
      expect(io.string).to include("rename_pedoman_heading: page code-of-conduct heading diganti")
    end

    it "dry-run reports and saves nothing" do
      expect(run(dry_run: true)).to eq(1)
      expect(io.string).to include("rename_pedoman_heading: page code-of-conduct akan diubah")
      expect(page.reload.body_markdown).to eq(body)
    end

    it "is idempotent and status reports pending work" do
      expect(described_class.status(io: io)).to eq(1)
      run
      expect(run).to eq(0)
      expect(io.string).to include("rename_pedoman_heading: page code-of-conduct tidak ada perubahan")
    end

    it "skips when the page does not exist" do
      page.destroy!
      run
      expect(io.string).to include("rename_pedoman_heading: page code-of-conduct belum ada, dilewati")
    end

    it "builds new setups with the new heading" do
      expect(Opini::PageContent.code_of_conduct("DikabarinAja")).to start_with("# Pedoman Komunitas DikabarinAja\n")
    end
  end

  describe "rename_pedoman (UX2)" do
    let(:old_title) { described_class::PEDOMAN_OLD_TITLE }
    let!(:page) do
      create(:page, slug: "code-of-conduct", title: old_title, body_markdown: "## Isi\n\nTeks final.\n",
                    is_top_level_path: true, template: "contained")
    end
    let!(:link) { create(:navigation_link, name: old_title, url: "/code-of-conduct", section: :other) }

    it "renames the page title and the existing link without creating a new link or touching the body" do
      expect { run }.not_to(change(NavigationLink, :count))
      expect(page.reload.title).to eq("Pedoman Komunitas")
      expect(page.body_markdown).to eq("## Isi\n\nTeks final.\n")
      expect(link.reload.name).to eq("Pedoman Komunitas")
      expect(io.string).to include("rename_pedoman: page code-of-conduct judul diganti")
    end

    it "bumps the cache key only when applying" do
      Settings::General.admin_action_taken_at = 1.day.ago
      expect { run(dry_run: true) }.not_to change(Settings::General, :admin_action_taken_at)
      expect { run }.to change(Settings::General, :admin_action_taken_at)
    end

    it "also matches the absolute local url" do
      link.update_columns(url: URL.url("/code-of-conduct"))
      run
      expect(link.reload.name).to eq("Pedoman Komunitas")
    end

    it "dry-run reports and saves nothing" do
      expect(run(dry_run: true)).to eq(2)
      expect(io.string).to include("akan diubah")
      expect(page.reload.title).to eq(old_title)
      expect(link.reload.name).to eq(old_title)
    end

    it "is idempotent" do
      run
      expect(run).to eq(0)
      expect(io.string).to include("tidak ada perubahan")
    end

    it "removes the old link when a link with the new name already exists" do
      create(:navigation_link, name: "Pedoman Komunitas", url: "/code-of-conduct", section: :other)
      run
      expect(NavigationLink.where(url: "/code-of-conduct").pluck(:name)).to eq(["Pedoman Komunitas"])
    end

    it "leaves unrelated links alone" do
      other = create(:navigation_link, name: old_title, url: "/elsewhere", section: :other)
      run
      expect(other.reload.name).to eq(old_title)
    end

    it "skips when the page does not exist" do
      page.destroy!
      link.destroy!
      expect(run).to eq(0)
      expect(io.string).to include("page code-of-conduct belum ada, dilewati")
    end
  end

  describe "remove_duplicate_hiburan_nav (UX3, UX-03c)" do
    let!(:canonical) { create(:navigation_link, name: "Hiburan & Komunitas", url: "/t/hiburan", section: :default) }
    let!(:duplicate) { create(:navigation_link, name: "Hiburan & Sport", url: "/t/hiburan", section: :default) }

    it "removes only the duplicate and keeps the canonical link" do
      expect(run).to eq(1)
      expect(NavigationLink.where(url: "/t/hiburan").pluck(:name)).to eq(["Hiburan & Komunitas"])
      expect(canonical.reload).to be_present
      expect(io.string).to include("remove_duplicate_hiburan_nav: tautan ##{duplicate.id}")
    end

    it "also matches the absolute local url" do
      duplicate.update_columns(url: URL.url("/t/hiburan"))
      run
      expect(NavigationLink.exists?(duplicate.id)).to be(false)
      expect(NavigationLink.exists?(canonical.id)).to be(true)
    end

    it "does not delete the duplicate when the canonical link is missing" do
      canonical.destroy!
      expect(run).to eq(0)
      expect(duplicate.reload).to be_present
      expect(io.string).to include("dilewati")
    end

    it "leaves a same-name link on another url and the canonical link alone" do
      other = create(:navigation_link, name: "Hiburan & Sport", url: "/olahraga", section: :default)
      run
      expect(other.reload).to be_present
    end

    it "dry-run reports and saves nothing, and does not clear the footer cache" do
      store = ActiveSupport::Cache::MemoryStore.new
      allow(Rails).to receive(:cache).and_return(store)
      store.write("navigation_links", [:stale])
      expect(run(dry_run: true)).to eq(1)
      expect(io.string).to include("akan diubah")
      expect(NavigationLink.exists?(duplicate.id)).to be(true)
      expect(store.read("navigation_links")).to eq([:stale])
    end

    it "clears the footer cache when applying and is idempotent" do
      store = ActiveSupport::Cache::MemoryStore.new
      allow(Rails).to receive(:cache).and_return(store)
      store.write("navigation_links", [:stale])
      run
      expect(store.read("navigation_links")).to be_nil
      expect(run).to eq(0)
      expect(io.string).to include("remove_duplicate_hiburan_nav: tidak ada perubahan")
    end
  end

  describe "link_help_pages (UX3, T-02)" do
    def make_page(slug, title)
      create(:page, slug: slug, title: title, body_markdown: "Isi.", is_top_level_path: true, template: "contained")
    end

    before do
      create(:navigation_link, name: "Kontak Pengaduan", url: "/contact", section: :other, position: 15)
    end

    it "adds links for existing pages at the end of section other, titled from Page#title" do
      make_page("kriteria-kurasi", "Kriteria Kurasi")
      make_page("program-topik", "Program Topik Pilihan & Kegiatan")

      expect(run).to eq(2)
      links = NavigationLink.where(section: :other).order(:position)
      expect(links.pluck(:name, :url)).to eq(
        [["Kontak Pengaduan", "/contact"], ["Kriteria Kurasi", "/kriteria-kurasi"],
         ["Program Topik Pilihan & Kegiatan", "/program-topik"]],
      )
      expect(links.pluck(:position)).to eq([15, 16, 17])
      expect(links.last.display_to).to eq("all")
      expect(links.last.icon).to include("<svg")
      expect(io.string).to include("link_help_pages: page lencana-penulis-terpercaya belum ada, dilewati")
    end

    it "skips a page whose link (relative or absolute url) already exists" do
      make_page("kriteria-kurasi", "Kriteria Kurasi")
      create(:navigation_link, name: "Kurasi", url: URL.url("/kriteria-kurasi"), section: :other)

      expect { run }.not_to change(NavigationLink, :count)
      expect(io.string).to include("link_help_pages: /kriteria-kurasi tidak ada perubahan")
    end

    it "dry-run reports and creates nothing" do
      make_page("lencana-penulis-terpercaya", "Lencana Penulis Terpercaya")
      expect { expect(run(dry_run: true)).to eq(1) }.not_to change(NavigationLink, :count)
      expect(io.string).to include("akan diubah")
    end

    it "is idempotent and clears the footer cache only on real changes" do
      make_page("kriteria-kurasi", "Kriteria Kurasi")
      store = ActiveSupport::Cache::MemoryStore.new
      allow(Rails).to receive(:cache).and_return(store)
      store.write("navigation_links", [:stale])
      run(dry_run: true)
      expect(store.read("navigation_links")).to eq([:stale])
      run
      expect(store.read("navigation_links")).to be_nil
      expect(run).to eq(0)
    end
  end

  # UX6 (T-01): URL gambar http:// tersimpan di DB diseragamkan ke https:// (hanya domain sendiri).
  describe "https_asset_urls" do
    let(:domain) { "portal.example.test" }
    let(:http_url) { "http://#{domain}/storage/uploads/articles/a.png" }
    let(:https_url) { "https://#{domain}/storage/uploads/articles/a.png" }
    let(:foreign_url) { "http://cdn.other.test/storage/uploads/articles/a.png" }
    let(:store) { ActiveSupport::Cache::MemoryStore.new }
    let(:protocol) { "https://" }

    before do
      allow(ApplicationConfig).to receive(:[]).and_call_original
      allow(ApplicationConfig).to receive(:[]).with("APP_PROTOCOL").and_return(protocol)
      allow(Rails).to receive(:cache).and_return(store)
      Settings::General.app_domain = domain
    end

    def make_article(**attrs)
      create(:article, published: true).tap { |article| article.update_columns(**attrs) }
    end

    context "when APP_PROTOCOL is https://" do
      it "rewrites main_image, social_image and video_thumbnail_url but leaves other domains alone" do
        a = make_article(main_image: http_url, social_image: http_url, video_thumbnail_url: http_url)
        b = make_article(main_image: foreign_url)
        run
        expect(a.reload.slice(:main_image, :social_image, :video_thumbnail_url).values).to all(eq(https_url))
        expect(b.reload.main_image).to eq(foreign_url)
        expect(io.string).to include("articles.main_image diperbarui (1 baris)")
      end

      it "rewrites the avatar URL inside the serialized cached_user" do
        article = create(:article, published: true)
        yaml = article.read_attribute_before_type_cast(:cached_user).to_s
        old_url = "http://#{domain}/storage/uploads/user/profile_image/1/x.jpg"
        stale = yaml.sub(/profile_image_url: ".*"/, %(profile_image_url: "#{old_url}"))
        expect(stale).to include(old_url)
        # SQL mentah: update_columns lewat serializer YAML akan meng-encode ulang string menjadi YAML ganda.
        Article.where(id: article.id).update_all(["cached_user = ?", stale])
        run
        article.reload
        expect(article.cached_user.profile_image_url).to eq("https://#{domain}/storage/uploads/user/profile_image/1/x.jpg")
        expect(article.cached_user.username).to eq(article.user.username)
      end

      it "rewrites own-domain links in body_markdown, re-renders html, and keeps title and dates" do
        front = "---\ntitle: Judul Lama\npublished: true\ntags: opini\n---\n\n"
        text = "![x](#{http_url})\n\nLihat [profil](http://#{domain}/seha) dan [lain](#{foreign_url}).\n"
        article = create(:article, published: true, body_markdown: front + text)
        published_at = Time.zone.parse("2026-12-01 10:00")
        edited_at = Time.zone.parse("2026-12-02 11:00")
        article.update_columns(published_at: published_at, edited_at: edited_at)
        title = article.reload.title
        run
        article.reload
        expect(article.body_markdown).to include("![x](#{https_url})", "(https://#{domain}/seha)", "(#{foreign_url})")
        expect(article.processed_html).to include(https_url)
        expect(article.processed_html).not_to include("http://#{domain}/")
        expect(article.title).to eq(title)
        expect(article.published_at).to eq(published_at)
        expect(article.edited_at).to eq(edited_at)
      end

      it "rewrites the profile social_image stored in profiles.data and organization social_image" do
        profile = create(:user).profile
        Profile.where(id: profile.id).update_all(["data = ?", { "social_image" => http_url }.to_json])
        foreign_profile = create(:user).profile
        Profile.where(id: foreign_profile.id).update_all(["data = ?", { "social_image" => foreign_url }.to_json])
        org = create(:organization)
        Organization.where(id: org.id).update_all(social_image: http_url)

        run
        expect(Profile.find(profile.id).social_image).to eq(https_url)
        expect(Profile.find(foreign_profile.id).social_image).to eq(foreign_url)
        expect(org.reload.social_image).to eq(https_url)

        io.truncate(0)
        io.rewind
        run
        expect(io.string).to include("profiles.data (social_image) tidak ada perubahan")
        expect(io.string).to include("organizations.social_image tidak ada perubahan")
      end

      it "rewrites string settings that use the own domain (logo keys) without touching other values" do
        Settings::General.resized_logo = nil
        Settings::General.original_logo = http_url
        Settings::General.main_social_image = foreign_url
        Settings::General.logo_png = http_url
        run
        expect(Settings::General.original_logo).to eq(https_url)
        expect(Settings::General.logo_png).to eq(https_url)
        expect(Settings::General.main_social_image).to eq(foreign_url)
        expect(io.string).to include("Settings::General.original_logo diperbarui")
      end

      it "does not call the logo setter, so the logo and its aspect ratio are untouched" do
        Settings::General.resized_logo = nil
        Settings::General.set_resized_logo_aspect_ratio("10 / 4")
        Settings::General.original_logo = http_url
        allow(Settings::General).to receive(:set_resized_logo).and_call_original
        run
        expect(Settings::General).not_to have_received(:set_resized_logo)
        expect(Settings::General.resized_logo_aspect_ratio).to eq("10 / 4")
      end

      it "rewrites a profile_image column that stores a full URL" do
        user = create(:user)
        user.update_columns(profile_image: http_url)
        run
        expect(user.reload.read_attribute_before_type_cast(:profile_image)).to eq(https_url)
      end

      it "is idempotent: the second run reports no change" do
        make_article(main_image: http_url)
        Settings::General.original_logo = http_url
        run
        expect(run).to eq(0)
        expect(io.string).to include("articles.main_image tidak ada perubahan", "Settings::General tidak ada perubahan")
      end

      it "dry-run reports counts per model/key and saves nothing" do
        article = make_article(main_image: http_url)
        Settings::General.original_logo = http_url
        expect(run(dry_run: true)).to eq(2)
        expect(io.string).to include("articles.main_image akan diubah (1 baris)",
                                     "Settings::General.original_logo akan diubah")
        expect(article.reload.main_image).to eq(http_url)
        expect(Settings::General.original_logo).to eq(http_url)
      end

      it "status reports the pending change" do
        make_article(main_image: http_url)
        described_class.status(io: io)
        expect(io.string).to include("articles.main_image perlu diterapkan")
      end

      it "does not bust caches or bump admin_action_taken_at on a dry-run" do
        make_article(main_image: http_url)
        allow(EdgeCache::BustArticle).to receive(:call)
        allow(Settings::General).to receive(:admin_action_taken_at=)
        run(dry_run: true)
        expect(EdgeCache::BustArticle).not_to have_received(:call)
        expect(Settings::General).not_to have_received(:admin_action_taken_at=)
      end

      it "busts the article edge cache and bumps admin_action_taken_at after a real change" do
        article = make_article(main_image: http_url)
        allow(EdgeCache::BustArticle).to receive(:call)
        Settings::General.admin_action_taken_at = 1.day.ago
        run
        expect(EdgeCache::BustArticle).to have_received(:call).with(article)
        expect(Settings::General.admin_action_taken_at).to be > 1.minute.ago
      end
    end

    context "when APP_PROTOCOL is http://" do
      let(:protocol) { "http://" }

      it "skips the step and changes nothing" do
        article = make_article(main_image: http_url)
        Settings::General.original_logo = http_url
        expect(run).to eq(0)
        expect(io.string).to include("https_asset_urls: APP_PROTOCOL bukan https://, dilewati")
        expect(article.reload.main_image).to eq(http_url)
        expect(Settings::General.original_logo).to eq(http_url)
      end
    end
  end

  # UX6: logo tanpa rasio tersimpan diisi dari ukuran logo (mencegah CLS pada img.site-logo__img).
  describe "logo_aspect_ratio" do
    let(:logo) { "https://portal.example.test/storage/uploads/logos/resized.png" }

    before do
      Settings::General.set_resized_logo_aspect_ratio(nil)
      Settings::General.resized_logo = nil
    end

    it "skips without a logo" do
      run
      expect(io.string).to include("logo_aspect_ratio: tidak ada logo, dilewati")
    end

    it "fills the ratio from the logo size, then is idempotent" do
      Settings::General.resized_logo = logo
      Settings::General.set_resized_logo_aspect_ratio(nil)
      allow(SafeFastImage).to receive(:size).with(logo, timeout: 5).and_return([200, 50])
      run
      expect(Settings::General.resized_logo_aspect_ratio).to eq("200 / 50")
      expect(run).to eq(0)
      expect(io.string).to include("logo_aspect_ratio: tidak ada perubahan")
    end

    it "reports and skips when the size cannot be read" do
      Settings::General.resized_logo = logo
      Settings::General.set_resized_logo_aspect_ratio(nil)
      allow(SafeFastImage).to receive(:size).and_return(nil)
      expect(run).to eq(0)
      expect(io.string).to include("ukuran logo tidak terbaca, dilewati")
      expect(Settings::General.resized_logo_aspect_ratio).to be_blank
    end

    it "dry-run does not fetch or save" do
      Settings::General.resized_logo = logo
      Settings::General.set_resized_logo_aspect_ratio(nil)
      allow(SafeFastImage).to receive(:size)
      expect(run(dry_run: true)).to eq(1)
      expect(SafeFastImage).not_to have_received(:size)
      expect(Settings::General.resized_logo_aspect_ratio).to be_blank
    end
  end
end
