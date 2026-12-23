class SportsWear < ApplicationRecord
  include CatalogItem

  # 정렬순서가 상품에만 있다.
  def self.catalog_order
    ['products.order_no', 'sports_wears.id']
  end
end
