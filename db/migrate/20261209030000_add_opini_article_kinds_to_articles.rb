class AddOpiniArticleKindsToArticles < ActiveRecord::Migration[8.0]
  def up
    # Strong Migrations tidak dapat memeriksa perubahan kolom individual di dalam change_table.
    # rubocop:disable Rails/BulkChangeTable
    add_column :articles, :opini_kind, :string, if_not_exists: true
    add_column :articles, :opini_sources, :text, if_not_exists: true
    add_column :articles, :opini_unverified, :boolean, default: false, null: false, if_not_exists: true
    add_column :articles, :opini_responds_to_id, :bigint, if_not_exists: true
    # rubocop:enable Rails/BulkChangeTable

    # Periksa penulisan baru langsung. Validasi tabel dilakukan terpisah tanpa menahan lock DDL ini.
    add_foreign_key :articles, :articles,
                    column: :opini_responds_to_id, on_delete: :nullify, name: :fk_articles_opini_responds_to,
                    validate: false, if_not_exists: true
  end

  def down
    remove_foreign_key :articles, column: :opini_responds_to_id, if_exists: true
    safety_assured do
      %i[opini_kind opini_sources opini_unverified opini_responds_to_id].each do |column|
        remove_column :articles, column, if_exists: true
      end
    end
  end
end
