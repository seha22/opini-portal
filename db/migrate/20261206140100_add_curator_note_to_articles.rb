class AddCuratorNoteToArticles < ActiveRecord::Migration[8.0]
  def change
    # Opini Portal (F4): catatan penulis untuk kurator/moderator; tidak pernah tampil publik.
    add_column :articles, :curator_note, :text
  end
end
