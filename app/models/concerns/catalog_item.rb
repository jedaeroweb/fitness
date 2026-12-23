# 상품(Product)에 딸린 과목, 락커, 운동복. enable 은 사용/미사용이고, 삭제한 것은 상품의 enable 이 꺼진다.
module CatalogItem
  extend ActiveSupport::Concern
  include CatalogListing

  included do
    belongs_to :product
    accepts_nested_attributes_for :product, update_only: true
    delegate :title, :price, :hide, to: :product
  end

  class_methods do
    def for_branch(branch_id)
      joins(:product).includes(:product).where(products: { branch_id: branch_id, enable: true }).order(*catalog_order)
    end

    def catalog_order
      %i[order_no product_id]
    end
  end
end
