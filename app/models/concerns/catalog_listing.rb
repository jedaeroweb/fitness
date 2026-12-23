# 상품 화면의 목록에서 쓰는 검색과 숨기기
module CatalogListing
  extend ActiveSupport::Concern

  included do
    scope :search_title, ->(word) { where("products.title LIKE ? ESCAPE '\\'", "%#{sanitize_sql_like(word.strip)}%") if word.present? }
  end

  # 새로 팔 수 없게 목록에서만 숨긴다. 이미 판 기록은 그대로 남는다.
  def hide
    update_attribute(:enable, false)
  end
end
