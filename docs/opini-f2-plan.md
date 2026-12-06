# Rencana Implementasi F2 — Beranda Editorial (Opini Portal)

Dibuat 6 Des 2026 dari penelusuran kode `staging` (c8e4c70ec). Acuan: spesifikasi bag. 1.2–1.3, `docs/rencana.md` F2, `AGENTS.md`.
Prinsip: adaptasi, bukan tulis ulang. Semua berkas baru di namespace `opini/`. Override inti hanya di **satu titik cabang**
(`StoriesController#handle_base_index`), ditambah 3 sentuhan satu baris (layout ×2, `views.scss` ×1).

---

## 0. Temuan penelusuran (yang menentukan desain)

| Hal | Temuan | Implikasi |
| :-- | :-- | :-- |
| Route beranda | `root "stories#index"` → `StoriesController#index` → `handle_base_index` (baris 239) → `render template: "articles/index"`. `/latest`, `/top/:timeframe`, `/curated`, `/discover`, `/following` juga masuk `handle_base_index` (lewat `params[:timeframe]`/`params[:feed_type]`). `/locale/:locale` juga. | Cabang cukup di `handle_base_index`, hanya bila `timeframe`, `feed_type`, `tag` kosong → feed bawaan tetap utuh di URL-nya. |
| Edge cache | `handle_base_index` memanggil `set_cache_control_headers(60, swr 60)` untuk anonim **dan** login (Fastly vary hanya `X-Loggedin`). `EdgeCacheSafetyCheck#current_user` mengembalikan string, bukan User, di jalur ter-cache. | View opini **dilarang** memakai `current_user`; hanya `user_signed_in?`. |
| Kartu artikel | `render_story_cards` (`app/helpers/story_card_helper.rb`) memanggil `current_user` **hanya** bila opsi `curation_view: true`; bookmark hanya bila `is_home_feed: true`. | Pakai `render_story_cards(stories)` tanpa dua opsi itu → aman di jalur ter-cache, dan redesain kartu F3 otomatis ikut. |
| Feed login | Login: `articles/index` merender `#homepage-feed` kosong, diisi Preact (`app/javascript/articles/Feed.jsx`) dari `/stories/feed/:timeframe?type_of=discover|following|curated` (tipe ditebak dari `localStorage.current_feed`). Anonim: server-render `stories/_main_stories_feed`, infinite scroll lewat `initScrolling.js#paginate` → `/search/feed_content` (terikat ke `#index-container` + `data-feed`). | Tak ada feed "featured" di kedua mekanisme; infinite scroll terikat erat ke DOM `articles/index`. Rencana: daftar server-render + "Muat lagi" (progressive enhancement, pola sama dengan soft-nav anonim di `_feed_nav.html.erb`: fetch halaman → ambil node → sisipkan). Satu jalur untuk anonim & login. |
| Preload layout | `layouts/application.html.erb:4` mem-*preload* `/stories/feed/?page=1&type_of=…`, 3 billboard feed, `/sidebars/home` bila login & `current_page?(root_path) || @home_page`. | Di beranda opini itu 5 request sia-sia (feed query berat). Perlu guard `&& !@opini_home` (1 baris). |
| "Pilihan" | `/curated` = `Articles::Feeds::Curated` → scope `favorited` (gem, `favorited_by_user_id`), **bukan** `featured`. `featured` di-set lewat `ArticlesController#admin_featured_toggle`; ada index `index_articles_on_featured_published_published_at` (featured, published, published_at DESC WHERE published). | Pilihan = `featured` (konsisten dengan hero & keputusan F5 "Flag Pilihan = featured bawaan"). Query sendiri yang memakai index tsb. `/curated` bawaan dibiarkan. |
| Top bar | `layouts/_top_bar.html.erb`: logo (`_logo`: `Settings::General.resized_logo` atau `community_name`), pencarian, Masuk/Buat Akun (anonim), Buat Post + notifikasi + menu (login). Sudah memenuhi logo/nama/cari/masuk-daftar. Kurang: baris kanal; tombol Tulis untuk anonim & mobile (`hidden m:flex`). | Top bar **tidak diubah**. Tambah partial `opini/_channel_bar` dirender tepat sesudah top bar. |
| Layout & InstantClick | Top bar & footer berada **di luar** `#page-content` (hanya dirender pada full page load). Footer di-cache 24 jam (`footer-and-signup-modal-…-#{formatted_admin_action_taken_at}…`). | Channel bar di layout = statis lintas navigasi; state aktif via skrip kecil idempoten. |
| Footer | `_footer.html.erb` sudah merender NavigationLink `default` (Beranda + 9 kanal) dan `other` (Tentang, Pedoman, Ketentuan, Privasi, Kontak). | Butir 6 sudah terpenuhi oleh F1 → **tanpa ubah markup footer**; hanya pembersihan tautan bawaan berbahasa Inggris (lihat bawah) + CSS opsional. |
| Label "Terms of Use" | Bukan dari `Page`; dari **NavigationLink** buatan `navigation_links:create` (`lib/tasks/add_navigation_links.rake:111`, nama "Terms of Use", url `/terms`, section other), dipanggil `forem:setup` ← `app_initializer:setup` saat boot **selama belum ada admin**. Juga membuat "Home", "Reading List", "Contact" (default), "Code of Conduct", "Privacy Policy" (other). Di staging, link ini berdampingan dengan link F1 (mis. "Ketentuan Penggunaan" `/terms`). Validasi unik `url` per `name`. | `Opini::Setup` menambah langkah `localize_default_navigation_links`: hapus duplikat / ganti nama. Cache: `Rails.cache "navigation_links-*"` (15 mnt, tanpa admin key) + fragmen berkunci `admin_action_taken_at` → setup harus bust. |
| Branding | `docker-compose.coolify-staging.yml:27` men-set `OPINI_COMMUNITY_NAME: ${OPINI_COMMUNITY_NAME:-Opini Portal}` → ENV selalu ada → `apply_setting` **selalu menimpa** nama yang sudah diubah admin tiap `opini:setup` jalan. **Bug terhadap syarat butir 8.** | Ubah semantik ENV jadi *seed* (lihat §4). |
| Helper cache | `release_adjusted_cache_key(path)` = path + `params[:locale]` + deploy + `admin_action_taken_at` + subforem; **tidak** memuat `I18n.locale` aktual (user login bisa punya locale lain). | Kunci cache opini wajib menyertakan `I18n.locale` eksplisit. |
| CSS | `views.scss` = daftar `@import 'views/…'` (sprockets sass), dimuat global di `<head>`. Breakpoint `$breakpoint-m 768`, `-l 1024`, `-xl 1280` di `config/import`. | Satu baris `@import 'opini/home';` → CSS global tanpa link tag baru, aman untuk InstantClick. |
| JS | esbuild meng-glob `app/javascript/packs/**/*` → pack baru otomatis ter-build. | Pack `opiniHome.js` (vanilla, idempoten). |
| i18n | `i18n-tasks` menyimpulkan locale dari data: **en, fr, id, pt**; `spec/i18n_spec.rb` gagal bila ada kunci hilang di salah satunya. | Kunci baru di 4 locale (fr/pt diterjemahkan; minimal salinan en bila ragu). |

---

## 1. Arsitektur

```
GET /  (StoriesController#index → handle_base_index)
  ├─ agent_page_request?  → (tetap bawaan)
  ├─ opini_home?  ── ya ──► render_opini_home   [concern Opini::HomeRendering]
  │                          @opini_home = true, @opini_filter, @opini_page
  │                          set_surrogate_key_header "main_app_home_page", "opini-home"
  │                          set_cache_control_headers(60, swr 60, sie 86_400)
  │                          render template: "opini/home/index"
  └─ tidak  → alur bawaan (articles/index) tanpa perubahan

opini_home? = Opini::Home.enabled? && request.format.html? &&
              params[:timeframe].blank? && params[:feed_type].blank? && params[:tag].blank?
Opini::Home.enabled? = FeatureFlag.enabled?(:opini_home)    # Flipper, default OFF
```

- **Toggle**: Feature Flag `opini_home` (admin > Feature Flags). Default mati → seluruh spec upstream (`spec/requests/stories_index_spec.rb`, dst.) tetap menguji beranda bawaan. `opini:setup` meng-enable **hanya bila flag belum pernah ada** (`FeatureFlag.exist?`), jadi bila admin mematikannya, setup tidak menyalakan ulang. ENV `OPINI_HOME_ENABLED=false` → setup melewati langkah ini. Tidak ada data update script (sesuai AGENTS.md).
- **Data dimuat malas di dalam fragment cache**: controller tidak query apa pun; view memanggil `Opini::Home::Queries` di dalam blok `cache(...)`. Cache hit = 0 query (pola yang sama dengan `layouts/_sidebar_tags`/`_main_nav`). Query menyimpan **ID** di `Rails.cache` (pola `navigation_links`), record dimuat ulang dengan kolom terbatas.
- **Satu jalur anonim & login**: konten beranda identik; perbedaan hanya lewat `user_signed_in?` (CTA, tombol Tulis). Feed personal Forem tetap di `/discover` (opsional: tab ke-4 "Untuk Anda" → `/discover`, hanya `if user_signed_in?`).
- **Feed bawaan tidak rusak**: `/latest`, `/top/week`, `/curated`, `/discover`, `/following`, `/t/:tag` tetap merender `articles/index` / tagged_articles bawaan. Flag off → `/` kembali bawaan seutuhnya.
- **Param**: hanya `filter` & `page` (keduanya ada di `config/fastly/snippets/safe_params_list.vcl`). `filter ∈ {terbaru, terpopuler, pilihan}` (lain → `terbaru`); `page` via `page_number_param` (non-skalar → 1), dibatasi `Opini::Home::MAX_PAGE = 20`.

### Tata letak (`opini/home/index`)
```
[top bar bawaan]
[opini/_channel_bar]   Beranda · 9 kanal (scroll horizontal) · [Tulis Artikel]       ← layout, global
<main #main-content .opini-home>
  [_trending]          "Topik Tren:" #tag #tag … (scroll horizontal)                 ← hanya page 1
  [_hero]              headline (2fr) | 3–4 pilihan (1fr); <1024px: bertumpuk          ← hanya page 1
  <div .opini-home__body>  grid minmax(0,1fr) 320px (≥1024px) ; 1 kolom di bawahnya
    <section> [_feed_tabs] Terbaru | Terpopuler | Pilihan
              [_feed] render_story_cards + [Muat lagi] (a href="/?filter=..&page=N+1")
    <aside>   [_sidebar_popular] [_sidebar_channels] [_sidebar_authors] [_write_cta]
[footer bawaan]  (NavigationLink: kanal + tata kelola)
```

---

## 2. Berkas

### 2a. Berkas baru (tanpa konflik merge)
| Berkas | Isi | ±baris |
| :-- | :-- | :-- |
| `app/services/opini/home.rb` | `module Opini::Home`: `FLAG = :opini_home`, `FILTERS = %w[terbaru terpopuler pilihan]`, `MAX_PAGE = 20`, `PER_PAGE = Article::DEFAULT_FEED_PAGINATION_WINDOW_SIZE (18)`, `.enabled?`, `.normalize_filter(value)`, `.cache_key(*parts)` → `["opini-home-v1", I18n.locale, RequestStore.store[:subforem_id], *parts].join("/")` | 40 |
| `app/services/opini/channels.rb` | `Opini::Channels.slugs` (dari `Opini::Setup::CHANNELS`), `.tags` → `Tag.where(name: slugs)` berurutan sesuai CHANNELS, kolom `id name pretty_name bg_color_hex text_color_hex` (dibungkus `Rails.cache` 1 jam lewat ID), `.channel_for(article)` → kanal pertama di `cached_tag_list_array` yang ada di slugs | 40 |
| `app/services/opini/home/queries.rb` | Semua query + cache ID (lihat §3) | 130 |
| `app/controllers/concerns/opini/home_rendering.rb` | `opini_home?`, `render_opini_home` (lihat §1) | 35 |
| `app/helpers/opini/home_helper.rb` | `opini_cache_key(*parts)` (gabung `release_adjusted_cache_key` + `I18n.locale` + `user_signed_in?`), `opini_feed_path(filter:, page: nil)`, `opini_load_stories(ids)` (muat + decorate + preload context_notes/organization/reaction counts dalam urutan ID), `opini_channel_badge(article)` | 70 |
| `app/views/opini/_channel_bar.html.erb` | `<nav class="opini-channel-bar" aria-label=…>` Beranda + 9 kanal (`tag_path`) + CTA Tulis (`new_path`; anonim → `sign_up_path(state: "new-user")`). Dibungkus `cache(opini_cache_key("channel-bar"), expires_in: 1.hour)`. Skrip inline kecil: tandai `aria-current` sesuai `location.pathname`, registrasi `InstantClick.on("change")` dijaga `window.__opiniChannelBarBound` | 45 |
| `app/views/opini/home/index.html.erb` | `content_for :page_meta` (salin pola meta/OG dari `articles/index` memakai `community_name`/`Settings::Community.community_description`), kerangka layout §1, `javascript_include_tag "opiniHome", defer: true` | 60 |
| `app/views/opini/home/_trending.html.erb` | baris tag tren (sembunyi bila kosong) | 20 |
| `app/views/opini/home/_hero.html.erb` + `_hero_item.html.erb` | headline (gambar 16:9 `cloud_cover_url`, fallback blok warna kanal, badge kanal, judul, `description`, avatar+nama dari `cached_user`, tanggal `<time datetime>`, `reading_time`) + daftar samping (thumb kecil + judul + penulis) | 70 |
| `app/views/opini/home/_feed_tabs.html.erb` | 3 tab `<a aria-current>` → `opini_feed_path(filter:)` | 20 |
| `app/views/opini/home/_feed.html.erb` | `<div id="opini-feed-list" data-opini-feed>` + `preload_tag_colors` + `render_story_cards(stories)` + empty-state per filter + `<a class="opini-load-more" href=… data-opini-load-more>` (hanya bila ada halaman berikut & page < MAX) | 35 |
| `app/views/opini/home/_sidebar.html.erb` + `_sidebar_popular`, `_sidebar_channels`, `_sidebar_authors`, `_write_cta` | 4 widget `crayons-card` | 110 |
| `app/assets/stylesheets/opini/_home.scss` | `@import 'config/import';` + kelas `.opini-channel-bar`, `.opini-trending`, `.opini-hero`, `.opini-home__body`, `.opini-feed-tabs`, `.opini-sidebar`, `.opini-load-more`. Aturan anti-overflow: semua grid child `min-width:0`, judul `overflow-wrap:anywhere`, baris scroll `overflow-x:auto; scrollbar-width:none; overscroll-behavior-x:contain`, gambar `aspect-ratio:16/9; object-fit:cover; width:100%` | 200 |
| `app/javascript/packs/opiniHome.js` | "Muat lagi": klik → `fetch(href, {headers:{'X-Requested-With':'XMLHttpRequest'}})` → `DOMParser` → ambil anak `#opini-feed-list` + `[data-opini-load-more]` baru → append/replace; panggil `initializeReadingListIcons`/`localizeArticleDates` bila tersedia; gagal → `location.href = href`. Idempoten: `node.dataset.initialized = 'true'`. Tanpa `current_user`, tanpa polling | 60 |
| `app/javascript/packs/__tests__/opiniHome.test.js` | Jest: append item, ganti tombol, idempoten, fallback | 60 |
| `config/locales/views/opini/{en,fr,pt,id}.yml` | kunci §5 | 4×45 |
| `spec/requests/opini/home_spec.rb` | §6 | 180 |
| `spec/services/opini/home/queries_spec.rb` | §6 | 120 |

### 2b. Berkas inti yang disentuh (wajib dibenarkan di `docs/HANDOFF.md`)
| Berkas | Perubahan | Alasan | ±baris |
| :-- | :-- | :-- | :-- |
| `app/controllers/stories_controller.rb` | `include Opini::HomeRendering` (dekat `helper ProfileHelper`) + di `handle_base_index`, **sesudah** blok `agent_page_request?` dan **sebelum** `unless user_signed_in?`: `return render_opini_home if opini_home?` | satu-satunya titik cabang; diletakkan sebelum `assign_feed_stories` agar query feed bawaan (LargeForemExperimental) tidak ikut jalan | +2 |
| `app/views/layouts/application.html.erb` | baris 4: `… (current_page?(root_path) \|\| @home_page) && !@opini_home %>`; sesudah `render "layouts/top_bar"` (baris 176): `<%= render "opini/channel_bar" if Opini::Home.enabled? %>` | hentikan 5 preload sia-sia; baris kanal global di bawah header | +1 / ~1 |
| `app/assets/stylesheets/views.scss` | `@import 'opini/home';` di akhir | CSS global tanpa link tag | +1 |
| `app/services/opini/setup.rb` (milik fork, bukan upstream) | §4 | butir 8 | +60 |
| `spec/services/opini/setup_spec.rb` (fork) | tes §4 | | +50 |
| `docker-compose.coolify-staging.yml` (fork) | `OPINI_COMMUNITY_NAME: ${OPINI_COMMUNITY_NAME:-}` (hapus default) | ENV kosong = tak ada paksaan | ~1 |

Dampak merge upstream: konflik hanya mungkin di 3 baris di atas (mudah diterapkan ulang). Tidak menyentuh model, Preact feed, `_feed_nav`, `_main_stories_feed`, `_top_bar`, `_footer`, routes.

---

## 3. Query & cache

Semua di `Opini::Home::Queries` (class methods). Basis: `Article.published.from_subforem.where("articles.score > ?", Articles::Feeds::Latest::MINIMUM_SCORE)`. Nilai `Rails.cache` = **array ID / tuple kecil**, bukan objek AR.

| Method | Query | Kunci `Rails.cache` (`Opini::Home.cache_key(...)`) | TTL |
| :-- | :-- | :-- | :-- |
| `hero_ids` → `{ headline: id, picks: [id…≤4], fallback: bool }` | `base.featured.order(published_at: :desc).limit(10).pluck(:id, Arel.sql("articles.main_image IS NOT NULL"))` (index featured/published_at) → headline = featured terbaru **bergambar**, kalau tak ada = featured terbaru; picks = sisanya ≤4. **Tanpa featured**: fallback `Articles::Feeds::Timeframe.call("week", number_of_articles: 5).pluck(:id)` dengan label "Sorotan Pekan Ini"; bila tetap kosong → `{}` dan partial hero tidak dirender | `hero` | 5 mnt |
| `feed_ids(filter:, page:)` | `terbaru`: `Articles::Feeds::Latest.call(minimum_score: Settings::UserExperience.home_feed_minimum_score, page:, number_of_articles: PER_PAGE).where("articles.score >= ?", Settings::UserExperience.index_minimum_score)` (= `/latest` anonim bawaan). `terpopuler`: `Articles::Feeds::Timeframe.call("week", page:, number_of_articles: PER_PAGE)` (= `/top/week`). `pilihan`: `base.featured.order(published_at: :desc).page(page).per(PER_PAGE)`. Ambil `PER_PAGE + 1` ID untuk tahu `has_next` tanpa COUNT | `feed/<filter>/<page>` | 90 dtk (sama dgn `main-stories-index`) |
| `popular_week_ids(limit: 5)` | `Articles::Feeds::Timeframe.call("week", number_of_articles: 5).pluck(:id)` | `popular-week` | 10 mnt |
| `trending_tags(limit: 10)` → `[[name, pretty_name], …]` | `ActsAsTaggableOn::Tagging.joins("INNER JOIN articles ON articles.id = taggings.taggable_id").where(taggable_type: "Article", context: "tags").merge(base.where(published_at: 7.days.ago..)).where.not(tag_id: Opini::Channels.tag_ids).group(:tag_id).order(Arel.sql("COUNT(*) DESC")).limit(limit).count` → `Tag.where(id:)`. Bila < 3: lengkapi dengan `Tag.from_subforem.where.not(name: Opini::Channels.slugs).where("taggings_count > 0").order(hotness_score: :desc)` | `trending-tags` | 30 mnt |
| `channel_activity` → `[[slug, count_7d], …]` | query tagging yang sama, dibatasi `tag_id IN channel_tag_ids`, `group(:tag_id).count`; urut count desc lalu urutan CHANNELS | `channel-activity` | 30 mnt |
| `active_author_ids(limit: 5)` → `[[user_id, count], …]` | `base.where(published_at: 30.days.ago..).group(:user_id).order(Arel.sql("COUNT(*) DESC")).limit(10).count` → `User.where(id:).includes(:roles)`, buang `spam_or_suspended?`, ambil 5 | `active-authors` | 30 mnt |

Pemuatan record (di helper, di dalam blok fragment cache): `Article.where(id: ids).limited_column_select` → urutkan sesuai `ids` → `ArticleDecorator.decorate_collection` → preload `context_notes` (scope `ContextNote.order(:id)`), `organization` (untuk ID ber-`organization_id`) dan reaction counts — meniru `StoriesController#preload_context_notes/preload_organizations/preload_reaction_counts` (private, jadi ditiru 10 baris di helper, bukan dipanggil). Verifikasi `limited_column_select` cukup untuk `render_story_cards`; jika kurang, pakai `select(*(Article.column_names - StoriesController::UNRENDERED_ARTICLE_COLUMNS))`.

**Fragment cache view** (`cache(opini_cache_key(...), expires_in:)`; kunci = `release_adjusted_cache_key` + `I18n.locale` + `user_signed_in?` + bagian):
- `channel-bar` 1 jam · `trending` 30 mnt · `hero` 5 mnt · `feed/<filter>/<page>` 90 dtk · `sidebar` 10 mnt.
- `formatted_admin_action_taken_at` di kunci → perubahan admin (nav link, setting) langsung membatalkan fragmen. Toggle featured **tidak** mem-bump kunci admin → hero/Pilihan diperbarui ≤5 mnt (+60 dtk edge); terdokumentasi, cukup untuk beta.
- Edge: `set_cache_control_headers(60, stale_while_revalidate: 60, stale_if_error: 86_400)` + surrogate `main_app_home_page`, `opini-home` (purge bawaan Forem untuk `main_app_home_page` tetap berlaku).
- Larangan: tidak ada `current_user`/`session_current_user_id` di `opini/**`; `render_story_cards` tanpa `curation_view`/`is_home_feed`.

---

## 4. `opini:setup` (butir 8)

1. **Branding tidak menimpa admin** — ubah `apply_setting`: tulis nilai hanya bila nilai sekarang *belum dikustomisasi*, yaitu `blank?`, `== klass.get_default(name)`, atau `==` placeholder fork (`DEFAULT_NAME`, `DEFAULT_TAGLINE`, …). ENV `OPINI_*` jadi *seed* (dipakai untuk mengisi, bukan memaksa). Paksa hanya dengan `OPINI_FORCE_BRANDING=true`. Logo tetap tidak disentuh. Hapus default `Opini Portal` di compose (§2b). Sesuaikan tes "applies branding from ENV" (nilai awal = default) + tes baru: nama admin bertahan walau `OPINI_COMMUNITY_NAME` di-set; `OPINI_FORCE_BRANDING=true` menimpa.
2. **`localize_default_navigation_links`** (baru, dipanggil sesudah `setup_navigation_links`). Peta upstream → fork, hanya menyentuh record dengan **nama Inggris persis** (nama hasil edit admin dibiarkan), url dicocokkan relatif atau absolut (`NavigationLink.normalize_url`):
   | upstream (`name`, `url`, section) | aksi |
   | :-- | :-- |
   | "Terms of Use" `/terms` other | hapus bila link fork "Ketentuan Penggunaan" `/terms` ada; selain itu ganti nama → "Ketentuan Penggunaan" |
   | "Code of Conduct" `/code-of-conduct` other | sama → "Pedoman Komunitas & Komentar" |
   | "Privacy Policy" `/privacy` other | sama → "Kebijakan Privasi" |
   | "Contact" `/contact` default | hapus (duplikat "Kontak Pengaduan" di other) |
   | "Home" `/` default | ganti nama → "Beranda" |
   | "Reading List" `/readinglist` default | ganti nama → "Daftar Bacaan" |
3. **Feature flag**: `FeatureFlag.enable(:opini_home) unless FeatureFlag.exist?(:opini_home) || ENV["OPINI_HOME_ENABLED"] == "false"`.
4. **Bust cache** di akhir `call`: `Settings::General.admin_action_taken_at = Time.current`; `Rails.cache.delete("navigation_links")` dan `delete("navigation_links-#{signed}-#{subforem_id}")` untuk `signed ∈ [true,false]`, `subforem_id ∈ [nil, *Subforem.pluck(:id)]`.
5. Halaman `Page "terms"` sudah berjudul "Ketentuan Penggunaan" dari F1 — tidak berubah.

---

## 5. Kunci i18n (`config/locales/views/opini/{id,en,fr,pt}.yml`, root `views.opini`)

| Kunci | id | en |
| :-- | :-- | :-- |
| `channel_bar.aria_label` | Kanal | Channels |
| `channel_bar.home` | Beranda | Home |
| `channel_bar.write` | Tulis Artikel | Write a Post |
| `home.heading` | Beranda %{community} | %{community} home |
| `trending.label` | Topik Tren | Trending Topics |
| `trending.aria_label` | Topik yang sedang ramai | Trending topics |
| `hero.aria_label` | Sorotan utama | Top stories |
| `hero.label_featured` | Pilihan Redaksi | Editors' Pick |
| `hero.label_fallback` | Sorotan Pekan Ini | This Week's Highlights |
| `hero.by` | oleh %{name} | by %{name} |
| `hero.reading_time.one/other` | %{count} menit baca | %{count} min read |
| `feed.tabs.aria_label` | Urutkan tulisan | Sort posts |
| `feed.tabs.terbaru` / `terpopuler` / `pilihan` | Terbaru / Terpopuler / Pilihan | Latest / Popular / Featured |
| `feed.tabs.personal` (opsional) | Untuk Anda | For You |
| `feed.load_more` | Muat lagi | Load more |
| `feed.loading` | Memuat… | Loading… |
| `feed.empty.terbaru` / `terpopuler` / `pilihan` | Belum ada tulisan. / Belum ada tulisan populer pekan ini. / Belum ada tulisan pilihan. | No posts yet. / No popular posts this week. / No featured posts yet. |
| `sidebar.popular.title` | Terpopuler Pekan Ini | Popular This Week |
| `sidebar.channels.title` | Kanal & Topik Aktif | Active Channels & Topics |
| `sidebar.channels.count.one/other` | %{count} tulisan | %{count} post / %{count} posts |
| `sidebar.authors.title` | Penulis Aktif | Active Writers |
| `sidebar.authors.count.one/other` | %{count} tulisan bulan ini | %{count} post this month / … posts … |
| `sidebar.cta.title` | Punya gagasan? | Have an idea? |
| `sidebar.cta.body` | Bagikan sudut pandangmu di %{community}. | Share your perspective on %{community}. |
| `sidebar.cta.button` | Mulai Menulis | Start Writing |
| `sidebar.cta.button_signed_out` | Daftar & Menulis | Sign up & Write |

fr/pt: terjemahan setara (variabel interpolasi identik). Nama portal selalu lewat `%{community}` = `community_name` — tidak ada "Opini Portal" di view/locale. Nama kanal dari `Tag#pretty_name` (DB, sesuai keputusan F1).

---

## 6. Rencana tes

`spec/requests/opini/home_spec.rb` (aktifkan flag: `allow(FeatureFlag).to receive(:enabled?).and_call_original; allow(FeatureFlag).to receive(:enabled?).with(:opini_home).and_return(true)`; buat tag kanal via `Opini::Setup.call(io: StringIO.new)` atau `create(:tag, name: slug, supported: true)`):
1. Flag off → `GET /` merender bawaan (`#index-container` ada, `.opini-home` tidak).
2. Flag on, anonim → 200; 9 tautan `/t/<slug>`; teks `Settings::Community.community_name` (set ke "Portal Uji") muncul, string "Opini Portal" tidak (anti-hardcode); tombol Tulis ada.
3. Hero: 2 artikel featured (satu bergambar lebih lama, satu tanpa gambar lebih baru) → headline = yang bergambar; picks memuat yang lain. Tanpa featured & tanpa artikel → 200, tanpa `.opini-hero`. Tanpa featured tapi ada artikel minggu ini → label "Sorotan Pekan Ini".
4. Tab: `?filter=terbaru` urut `published_at` desc; `?filter=terpopuler` tidak memuat artikel > 7 hari; `?filter=pilihan` hanya featured; `?filter=xyz` → perilaku terbaru; `?page=2` memuat item ke-19+; `?page=999` → 200 + empty-state; `page[]=2` → 200; tautan "Muat lagi" hanya ada bila ada halaman berikut.
5. Login → 200; **tidak ada** `link[rel=preload][href^="/stories/feed"]`; dengan artikel ber-`favorited_by_user_id` di feed tidak error (regresi `EdgeCacheSafetyCheck`).
6. Tren: tag non-kanal dengan artikel 7 hari tampil, tag kanal tidak.
7. Sidebar: judul 4 widget ada; penulis tersuspensi tidak tampil di Penulis Aktif.
8. Regresi bawaan dengan flag on: `/latest`, `/top/week`, `/curated` → 200 dan merender `#index-container` (bukan opini).
9. `/locale/en` (atau `I18n.with_locale(:en)`) → teks en ("Latest").

`spec/services/opini/home/queries_spec.rb`: urutan & batas `hero_ids`, fallback, `feed_ids` + `has_next`, `MAX_PAGE`, `trending_tags` eksklusi + fallback hotness, `channel_activity`, `active_author_ids`; satu contoh dengan `Rails.cache` memory store (`allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)`) memastikan pemanggilan kedua tanpa query (`expect { … }.not_to exceed_query_limit` bila matcher tersedia, else hitung via `ActiveSupport::Notifications`).

`spec/services/opini/setup_spec.rb` (tambahan): link "Terms of Use" `/terms` hilang/berganti "Ketentuan Penggunaan" dan tidak ada duplikat; "Home" → "Beranda"; link dengan nama hasil edit admin tidak disentuh; nama admin bertahan walau `OPINI_COMMUNITY_NAME` di-set; `OPINI_FORCE_BRANDING`; flag di-enable sekali dan tidak dinyalakan ulang setelah `FeatureFlag.disable`; idempoten.

Wajib lulus juga: `spec/requests/stories_index_spec.rb`, `spec/requests/stories/feeds_spec.rb`, `spec/i18n_spec.rb`, `spec/services/opini`. Jest `opiniHome.test.js`. Lint: `bundle exec rubocop` (berkas Ruby baru/ubah), `bundle exec erblint app/views/opini`, `yarn lint:frontend`.
Manual (dev server, flag on, data seed + beberapa featured): anonim & login di lebar **1280** dan **390** — konsol `document.documentElement.scrollWidth <= window.innerWidth` harus `true`; baris kanal/tren bisa digeser; hero bertumpuk di mobile; "Muat lagi" berfungsi & tetap jalan setelah navigasi InstantClick bolak-balik (tanpa listener ganda); dark theme terbaca.

---

## 7. Pembagian kerja (berurutan, masing-masing bisa dites mandiri)

### Brief 1 — Fondasi, titik cabang, setup (tanpa UI final)
- Buat `Opini::Home`, `Opini::Channels`, concern `Opini::HomeRendering`, helper `Opini::HomeHelper` (`opini_cache_key`, `opini_feed_path`).
- Sentuh inti: `stories_controller.rb` (+2), `application.html.erb` baris 4 (guard preload), `views.scss` (+1) dengan `opini/_home.scss` kosong-kerangka.
- `opini/home/index.html.erb` kerangka (meta, `<main id="main-content" class="opini-home">`, heading SR-only, placeholder tab) — sudah 200.
- `opini:setup` §4 lengkap (branding seed, nav link lokal, flag, bust cache) + compose.
- Locale skeleton `views.opini` 4 bahasa (kunci yang dipakai brief ini).
- Tes: setup_spec (§6), home_spec butir 1, 5 (preload), 8.
- Selesai bila: flag off = bawaan identik; flag on = halaman kerangka 200 anonim & login; i18n_spec hijau.

### Brief 2 — Header kanal, topik tren, footer
- `opini/_channel_bar.html.erb` + render di layout (+1 baris) + skrip aria-current idempoten; CSS scroll horizontal, CTA Tulis selalu terlihat di 390px.
- `Queries.trending_tags`, `Opini::Channels.tags`, partial `_trending` (page 1 saja).
- Footer: verifikasi tautan tata kelola + kanal tampil setelah setup (tanpa ubah markup); CSS kecil opsional untuk `.footer__nav-links`.
- Tes: home_spec butir 2, 6; queries_spec trending.

### Brief 3 — Hero + feed bertab + Muat lagi
- `Queries.hero_ids`, `feed_ids`; helper `opini_load_stories` (preload meniru StoriesController), `opini_channel_badge`.
- Partial `_hero`, `_hero_item`, `_feed_tabs`, `_feed`; pack `opiniHome.js` + Jest.
- Fragment cache hero (5 mnt) & feed (90 dtk) dengan kunci §3.
- Tes: home_spec butir 3, 4, 5 (favorited), 9; queries_spec hero/feed; Jest.

### Brief 4 — Sidebar, caching akhir, QA responsif, dokumentasi
- `Queries.popular_week_ids`, `channel_activity`, `active_author_ids`; partial sidebar + `_write_cta` (beda `user_signed_in?`); fragment cache 10 mnt.
- Audit: grep `current_user|session_current_user_id` di `app/views/opini app/helpers/opini app/services/opini` = 0; uji cache hit tanpa query.
- QA manual 1280/390 anonim & login, dark theme; perbaiki overflow.
- Perbarui `docs/HANDOFF.md` (bagian F2: berkas inti + alasan + dampak merge/aset, cara toggle flag, TTL cache, catatan featured ≤5 mnt) dan `docs/rencana.md` (status F2).
- Tes: home_spec butir 7; seluruh spec terkait + lint.

---

## 8. Risiko & catatan
- `opini:setup` perlu dijalankan ulang di staging (scheduled task `opini-setup`) agar flag menyala dan link Inggris dibersihkan; `navigation_links:create` hanya membuat ulang link bila belum ada admin atau `CREATE_NAVIGATION_LINKS` di-set.
- Beranda opini tidak dipersonalisasi untuk user login (by design editorial); feed personal tetap di `/discover`/`/following`.
- Pilihan = `featured`, bukan gem/`favorited` (`/curated` bawaan). Bila redaksi ingin gem juga dihitung, ubah satu scope di `Queries` (`featured.or(favorited)`).
- `Settings::UserExperience.public` false → edge cache tidak aktif (bawaan); fragment cache tetap bekerja.
- Kartu feed memakai kartu bawaan Forem; tampilan editorial kartu = F3 (otomatis ikut karena lewat `render_story_cards`).
