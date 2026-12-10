module Settings
  # Konfigurasi editorial memakai tabel Settings::General yang sudah tersedia.
  class Opini < Base
    self.table_name = "site_configs"

    setting :primary_channels, type: :array, default: -> { ::Opini::Channels.slugs.first(6) }
    setting :ranking_widgets_min_articles, type: :integer, default: 30
  end
end
