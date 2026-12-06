class AddMainImageCaptionToArticles < ActiveRecord::Migration[8.0]
  def change
    # Opini Portal (F4): keterangan/sumber gambar cover; nullable, tanpa default, tanpa backfill.
    add_column :articles, :main_image_caption, :string
  end
end
