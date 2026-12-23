class Product < ApplicationRecord
  include CatalogListing

  validates_presence_of :title, :price
  validates :order_no, numericality: { only_integer: true }
  validates :price, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  belongs_to :branch, counter_cache: true
  belongs_to :product_category, counter_cache: true, :optional => true
  has_many :order_products
  has_many :orders, through: :order_products
  has_many :account_products, dependent: :nullify
  has_one :product_picture, dependent: :destroy
  has_one :product_content, dependent: :destroy
  has_one :course, dependent: :destroy
  has_one :locker, dependent: :destroy
  has_one :sports_wear, dependent: :destroy
  accepts_nested_attributes_for :product_picture, allow_destroy: true
  accepts_nested_attributes_for :product_content, allow_destroy: true, update_only: true, :reject_if => lambda { |c| c[:content].blank? }

  # 과목과 락커는 각자의 정렬순서를 쓰지만, 번호는 지점의 상품 전체에서 이어진다.
  def self.for_branch(branch_id)
    left_outer_joins(:course, :locker, :sports_wear).where(branch_id: branch_id, enable: true)
      .order(Arel.sql('COALESCE(courses.order_no, lockers.order_no, products.order_no)'), :id)
  end

  # 새 상품은 맨 뒤에 놓는다.
  def self.next_order_no(branch_id)
    for_branch(branch_id).preload(:course, :locker, :sports_wear).map { |product| product.sellable.order_no }.max.to_i + 1
  end

  # product 를 neighbor 의 바로 앞이나 뒤로 옮기고 1번부터 다시 매긴다. 전체, 과목, 락커, 운동복 화면의 순서가 서로 맞는다.
  def self.move(product, neighbor, after:)
    return if product == neighbor

    transaction do
      products = for_branch(product.branch_id).preload(:course, :locker, :sports_wear).to_a
      products.delete(product)
      products.insert(products.index(neighbor) + (after ? 1 : 0), product)
      products.each.with_index(1) do |item, number|
        target = item.sellable
        target = item if target.is_a?(SportsWear)
        target.update_columns(order_no: number) unless target.order_no == number
      end
    end
  end

  # 삭제. 목록에서만 숨기고 이미 판 기록은 그대로 남긴다.
  def hide
    update_attribute(:enable, false)
  end

  # 이 상품의 과목, 락커, 운동복. 어디에도 속하지 않는 일반 상품이면 자신
  def sellable
    course || locker || sports_wear || self
  end

  # 과목, 락커, 운동복과 같은 화면을 쓰기 위한 이름
  def product
    self
  end

  # 적어 둔 메모를 비워서 저장하면 지운다.
  def product_content_attributes=(attributes)
    super(product_content&.persisted? && attributes[:content].blank? ? { _destroy: true } : attributes)
  end
end
