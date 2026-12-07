# Fork Opini Portal (F7a): antrean tinjauan pra-terbit. Tabel baru, tanpa ALTER pada articles/users.
class CreateArticleReviews < ActiveRecord::Migration[8.0]
  def change
    create_table :article_reviews do |t|
      t.references :article, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.references :author, null: false, index: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.string :state, null: false
      t.integer :round, null: false, default: 1
      t.string :channel
      t.datetime :requested_published_at
      t.datetime :submitted_at, null: false
      t.references :reviewer, foreign_key: { to_table: :users, on_delete: :nullify }
      t.datetime :reviewed_at
      t.string :content_digest
      t.timestamps
    end

    add_index :article_reviews, :submitted_at, where: "state = 'menunggu_tinjauan'",
                                               name: "index_article_reviews_pending_on_submitted_at"
    add_index :article_reviews, %i[author_id state]
    add_index :article_reviews, %i[channel state]
  end
end
