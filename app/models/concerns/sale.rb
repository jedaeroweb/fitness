# 상품을 팔면서 주문, 정산을 함께 저장하는 모델(락커 대여, 수강)의 공통 기능
# 쓰는 쪽은 order, quantity 와 sold_product 가 있어야 한다.
module Sale
  extend ActiveSupport::Concern

  PAYMENT_METHODS = %w[card cash mix].freeze

  included do
    belongs_to :order
    has_many :order_products, through: :order

    # 폼에서 주문, 정산으로 나뉘어 저장되는 값
    attribute :user_id, :integer
    attribute :price, :integer
    attribute :payment_method, :string, default: 'card'
    attribute :mix_cash, :integer, default: 0
    attribute :mix_card, :integer, default: 0
    attribute :transaction_date, :date
    attribute :content, :string

    validates :start_date, :end_date, presence: true
    validates :quantity, numericality: { only_integer: true, in: 1..200 }
    validate :end_date_after_start_date

    with_options on: :sale do
      validates :price, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
      validates :transaction_date, presence: true
      validates :payment_method, inclusion: { in: PAYMENT_METHODS }
      validate :mix_matches_price
      validate :user_belongs_to_branch
    end
  end

  class_methods do
    def payment_amounts(method, amount, mix_cash, mix_card)
      case method
      when 'cash' then { Payment::CASH => amount.to_i }
      when 'mix' then { Payment::CASH => mix_cash.to_i, Payment::CARD => mix_card.to_i }
      else { Payment::CARD => amount.to_i }
      end
    end
  end

  def user
    order&.user || User.find_by(id: user_id)
  end

  # 수정 폼에 저장된 주문, 정산 값을 채운다.
  def load_sale
    paid = purchases.includes(:account_payments).to_h { |account| [account.account_payments.first&.payment_id, account.account] }
    cash, card = paid[Payment::CASH].to_i, paid[Payment::CARD].to_i
    self.payment_method = cash.positive? ? (card.positive? ? 'mix' : 'cash') : 'card'
    assign_attributes(user_id: order.user_id, price: order.sell_price, mix_cash: cash, mix_card: card,
                      transaction_date: purchases.minimum(:transaction_date) || order.last_transaction_date, content: order.order_content&.content)
    self
  end

  # 주문, 정산과 함께 저장한다.
  def save_sale(branch_id)
    saved = transaction do
      prepare_order(branch_id)
      raise ActiveRecord::Rollback unless save(context: :sale)

      save_content
      save_purchases
      true
    end
    # 원인은 다른 항목에 나오므로 "주문이 올바르지 않다"는 말은 뺀다.
    errors.delete(:order) if errors.size > 1
    saved || false
  end

  private

  # 수정할 때 상품과 수량이 그대로면 그 사이 상품 가격이 바뀌어도 처음 원가격을 지킨다.
  def keep_original_price?
    persisted? && !quantity_changed?
  end

  # 할인하기 전 가격
  def full_price
    sold_product.price * quantity
  end

  def purchases
    order.accounts.where(account_category_id: Account::PURCHASE, enable: true)
  end

  def prepare_order(branch_id)
    self.order ||= Order.new(branch_id: branch_id, user_id: user_id)
    return unless sold_product && price && quantity

    original = [keep_original_price? ? order.total_price : full_price, price].max
    order.assign_attributes(total_price: original, total_discount: original - price, total_payment: price)
    order.last_transaction_date = transaction_date if transaction_date

    line = order.order_products.first || order.order_products.build
    line.assign_attributes(product: sold_product, price: price, quantity: quantity)
    line.save! if line.persisted?
    order.save! if order.persisted?
  end

  def save_content
    if content.present?
      (order.order_content || order.build_order_content).update!(content: content)
    else
      order.order_content&.destroy!
    end
  end

  def save_purchases
    amounts = self.class.payment_amounts(payment_method, price, mix_cash, mix_card).select { |_, amount| amount.positive? }
    saved = purchases.includes(:account_payments).to_a
    return if saved.to_h { |a| [a.account_payments.first&.payment_id, a.account] } == amounts && saved.all? { |a| a.transaction_date == transaction_date }

    saved.each(&:destroy!)
    Account.record!(order: order, product: sold_product, category: Account::PURCHASE, amounts: amounts, date: transaction_date)
  end

  def end_date_after_start_date
    errors.add(:end_date, :before_start_date) if start_date && end_date && end_date < start_date
  end

  def mix_matches_price
    return unless payment_method == 'mix'

    amounts = [mix_cash.to_i, mix_card.to_i]
    errors.add(:base, :mix_mismatch) if amounts.any?(&:negative?) || amounts.sum != price
  end

  def user_belongs_to_branch
    errors.add(:user_id, :blank) if order.user.nil? || order.user.branch_id != order.branch_id
  end
end
