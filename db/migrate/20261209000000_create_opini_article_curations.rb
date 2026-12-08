# Fork Opini Portal (F8): status kurasi terlihat (Artikel Utama, Diangkat Kembali). Tabel baru, tanpa ALTER
# pada articles/users, tanpa mengubah data lama.
class CreateOpiniArticleCurations < ActiveRecord::Migration[8.0]
  def change
    create_table :opini_article_curations, if_not_exists: true do |t|
      t.references :article, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.datetime :headline_at
      t.references :headline_by, index: false, foreign_key: { to_table: :users, on_delete: :nullify }
      t.datetime :resurfaced_at
      t.references :resurfaced_by, index: false, foreign_key: { to_table: :users, on_delete: :nullify }
      t.timestamps
    end

    add_index :opini_article_curations, :headline_at, where: "headline_at IS NOT NULL",
                                                      name: "index_opini_curations_on_headline_at",
                                                      if_not_exists: true
    add_index :opini_article_curations, :resurfaced_at, where: "resurfaced_at IS NOT NULL",
                                                        name: "index_opini_curations_on_resurfaced_at",
                                                        if_not_exists: true
  end
end
