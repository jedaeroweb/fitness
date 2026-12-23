# 상품 화면의 목록에서 쓰는 검색
module CatalogListing
  extend ActiveSupport::Concern

  included do
    scope :search_title, ->(word) { where("products.title LIKE ? ESCAPE '!'", "%#{sanitize_sql_like(word.strip, '!')}%") if word.present? }
  end
end
