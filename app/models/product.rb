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

  # 과목, 락커, 운동복으로 숨긴 것은 뺀다. 과목과 락커는 각자의 정렬순서를 쓴다.
  def self.for_branch(branch_id)
    left_outer_joins(:course, :locker, :sports_wear).where(branch_id: branch_id, enable: true)
      .where('COALESCE(courses.enable, lockers.enable, sports_wears.enable, 1) = 1')
      .order(Arel.sql('COALESCE(courses.order_no, lockers.order_no, products.order_no)'), :id)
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
