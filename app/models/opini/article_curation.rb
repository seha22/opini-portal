module Opini
  # Fork Opini Portal (F8): status kurasi terlihat per artikel (Artikel Utama, Diangkat Kembali).
  # "Pilihan" tetap Article#featured bawaan Forem. Semua aksi lewat Opini::Curation.
  class ArticleCuration < ApplicationRecord
    self.table_name = "opini_article_curations"

    belongs_to :article
    belongs_to :headline_by, class_name: "User", optional: true
    belongs_to :resurfaced_by, class_name: "User", optional: true

    validates :article_id, uniqueness: true

    # Aktif = artikel masih terbit dan (untuk Utama) masih Pilihan. Mencabut Pilihan lewat jalur mana pun
    # (mis. Admin Forem) otomatis menyembunyikan Utama tanpa menyentuh model Article.
    scope :active_headlines, lambda {
      joins(:article).merge(Article.published.from_subforem.featured)
        .where.not(headline_at: nil).order(headline_at: :desc, id: :desc)
    }
    scope :active_resurfaced, lambda {
      joins(:article).merge(Article.published.from_subforem)
        .where.not(resurfaced_at: nil).order(resurfaced_at: :desc, id: :desc)
    }
  end
end
