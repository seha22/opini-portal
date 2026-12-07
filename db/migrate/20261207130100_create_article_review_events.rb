# Fork Opini Portal (F7a): riwayat tinjauan (append-only). Event bertahan walau baris review dihapus
# (penulis menarik ajuan), karena itu article_review_id nullable dan FK-nya nullify.
class CreateArticleReviewEvents < ActiveRecord::Migration[8.0]
  def change
    create_table :article_review_events do |t|
      t.references :article_review, index: true, foreign_key: { on_delete: :nullify }
      t.references :article, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :actor, index: false, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :kind, null: false
      t.integer :round
      t.string :reason_codes, array: true, null: false, default: []
      t.text :note
      t.text :internal_note
      t.datetime :created_at, null: false
    end

    add_index :article_review_events, %i[article_id created_at]
    add_index :article_review_events, %i[actor_id kind created_at],
              name: "index_article_review_events_on_actor_kind_created_at"
  end
end
