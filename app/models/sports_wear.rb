class SportsWear < ApplicationRecord
  include CatalogItem

  # 정렬순서가 상품에만 있다.
  delegate :order_no, :order_no=, to: :product

  def self.catalog_order
    ['products.order_no', 'products.id']
  end
end
