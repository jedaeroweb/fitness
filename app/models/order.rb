class Order < ApplicationRecord
  after_initialize :default_values

  validates_presence_of :user_id, :total_price, :total_discount, :total_payment
  belongs_to :branch, counter_cache: true
  belongs_to :user, counter_cache: true
  has_many :account_orders, dependent: :nullify
  has_many :order_products, dependent: :destroy
  has_many :products, through: :order_products
  has_many :accounts, through: :account_orders
  has_many :enrolls, dependent: :destroy
  has_many :locker_rentals, dependent: :destroy
  has_many :sports_wear_rentals, dependent: :destroy
  has_one :order_content, dependent: :destroy
  has_many :order_ends, dependent: :destroy
  has_many :user_stop_orders, dependent: :destroy
  has_many :user_stops, through: :user_stop_orders
  has_one :user_stop_custom, dependent: :destroy

  validates :order_products, presence: true
  accepts_nested_attributes_for :order_products, allow_destroy: true
  accepts_nested_attributes_for :accounts, allow_destroy: true
  accepts_nested_attributes_for :order_content, allow_destroy: true, :reject_if => lambda { |c| c[:content].blank? }

  # 주문을 취소하거나 다른 회원에게 넘기면 두 회원의 출입 권한을 맞춘다.
  after_update -> { User.where(id: [user_id, user_id_before_last_save].compact).find_each { |member| AccessController.sync_later(member) } },
               if: -> { saved_change_to_enable? || saved_change_to_user_id? }

  # 할인을 뺀 실제 판매가격
  def sell_price
    total_price - total_discount
  end

  # 휴회하면 기간을 미루는 것. 횟수로 쓰는 PT 는 미루지 않는다.
  def stoppable_sales
    [*enrolls.reject(&:counted?), *locker_rentals].select(&:enable?)
  end

  private

  def default_values
    self.last_transaction_date ||= Date.today
  end
end
