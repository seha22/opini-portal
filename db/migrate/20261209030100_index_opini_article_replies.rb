class IndexOpiniArticleReplies < ActiveRecord::Migration[8.0]
  disable_ddl_transaction!

  INDEX = "index_articles_on_opini_reply_origin".freeze
  FOREIGN_KEY = "fk_articles_opini_responds_to".freeze

  def up
    safety_assured do
      with_direct_connection do |conn|
        valid = conn.exec(<<~SQL).first&.fetch("indisvalid")
          SELECT indisvalid FROM pg_index
          WHERE indrelid = to_regclass('articles') AND indexrelid = to_regclass('#{INDEX}')
        SQL
        if valid != "t"
          conn.exec("DROP INDEX CONCURRENTLY IF EXISTS #{INDEX}") if valid
          conn.exec(<<~SQL)
            CREATE INDEX CONCURRENTLY #{INDEX} ON articles (opini_responds_to_id, published_at DESC, id DESC)
            WHERE opini_responds_to_id IS NOT NULL
          SQL
        end

        validated = conn.exec(<<~SQL).first&.fetch("convalidated")
          SELECT convalidated FROM pg_constraint
          WHERE conrelid = to_regclass('articles') AND conname = '#{FOREIGN_KEY}'
        SQL
        conn.exec("ALTER TABLE articles VALIDATE CONSTRAINT #{FOREIGN_KEY}") unless validated == "t"
      end
    end
  end

  def down
    safety_assured do
      with_direct_connection { |conn| conn.exec("DROP INDEX CONCURRENTLY IF EXISTS #{INDEX}") }
    end
  end

  private

  # Keep the timeout setting on the direct connection across nontransactional DDL statements.
  def with_direct_connection
    params = connection.raw_connection.conninfo_hash.compact
    if params[:host]&.include?("-pooler")
      params[:host] = params[:host].sub("-pooler", "")
      params.delete(:hostaddr)
    end
    params[:options] = [params[:options], "-c statement_timeout=0"].compact_blank.join(" ")
    conn = PG::Connection.connect(params)
    yield conn
  ensure
    conn&.close
  end
end
