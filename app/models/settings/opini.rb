module Settings
  # Konfigurasi editorial memakai tabel Settings::General yang sudah tersedia.
  class Opini < Base
    self.table_name = "site_configs"

    setting :primary_channels, type: :array, default: -> { ::Opini::Channels.slugs.first(6) }
    setting :ranking_widgets_min_articles, type: :integer, default: 30
    # Fork Opini Portal (OD-19): slug tag kurasi beranda (lihat Opini::Config::TAG_LIST_LIMITS). Kosong = fallback.
    setting :story_tags, type: :array, default: []
    setting :liputan_tags, type: :array, default: []
    setting :topic_tags, type: :array, default: []
    # Fork Opini Portal (OD-19 Fase 2): baris `URL | Judul` kanonik (lihat Opini::Videos). Pemisah baris saja
    # karena judul boleh berisi koma/titik koma.
    setting :video_urls, type: :array, default: [], separator: "\n"
  end
end
