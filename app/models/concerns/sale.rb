# 상품을 팔면서 주문, 정산을 함께 저장하는 모델(락커 대여, 수강)의 공통 기능
# 쓰는 쪽은 order, quantity, start_date, end_date 와 sold_product 가 있어야 한다.
# 종료일이 지났거나(expired) 직원이 종료해서 order_ends 에 기록이 있으면(ended) 끝난 것이다.
module Sale
  extend ActiveSupport::Concern

  PAYMENT_METHODS = %w[card cash mix].freeze

  included do
    scope :not_ended, -> { where.not(order_id: OrderEnd.select(:order_id)) }
    # 그날 하루가 끝날 때까지 쓸 수 있는(쓸 수 있었던) 것. 시작일은 보지 않는다.
    scope :open_on, ->(date) { where(end_date: date..).where.not(order_id: OrderEnd.where(created_at: ..date.end_of_day).select(:order_id)) }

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

  # 직원이 종료했다.
  def ended?
    order&.order_end.present?
  end

  # 종료했거나 종료일이 지났다.
  def over?
    status.in?(%i[ended expired])
  end

  def status
    return :ended if ended?
    return :expired if end_date < Date.current

    start_date > Date.current ? :reserved : :using
  end

  # 종료 처리. 아직 시작하지 않은 예약은 기간을 그대로 두고 취소한다. end_on 이 미래면 order_ends 에 남기지 않고 종료일만 바꾼다.
  # refund: { Payment::CASH => 1000 }
  def finish(end_on:, refund: nil)
    order.with_lock do
      reserved = status == :reserved
      errors.clear
      next errors.add(:base, :already_ended) && false if ended?

      errors.add(:end_date, :invalid) if !reserved && (end_on.nil? || !(start_date..end_date).cover?(end_on))
      errors.add(:base, :invalid_refund) if refund && !valid_refund?(refund)
      next false if errors.any?

      order.create_order_end!(origin_end_date: end_date, change_end_date: reserved ? end_date : end_on) if reserved || end_on <= Date.current
      # 줄이기만 하므로 락커 번호가 비었는지 같은 검사는 하지 않는다.
      self.end_date = end_on unless reserved
      save!(validate: false)
      if refund
        Account.record!(order: order, product: sold_product, category: Account::REFUND, amounts: refund, date: Date.current)
        order.update_columns(last_transaction_date: Date.current, updated_at: Time.current)
      end
      true
    end
  end

  # 종료일의 기본값. 원래 종료일까지는 앞으로의 날짜도 고를 수 있다.
  def last_end_on
    [Date.current, end_date].min
  end

  # 남은 만큼 계산한 환불금액(천원 단위)
  def calculated_refund
    total, left = refund_units
    return 0 unless total.positive? && left.positive?

    [(order.total_payment * left / total).round(-3), refundable].min
  end

  # 결제한 금액에서 이미 환불한 것을 뺀, 더 환불할 수 있는 금액
  def refundable
    [order.total_payment - order.accounts.where(account_category_id: Account::REFUND, enable: true).sum(:account), 0].max
  end

  # 끝난 것을 주문과 함께 지운다. 받은 돈의 기록(정산)은 남긴다. 아직 끝나지 않았으면 false
  def remove
    return false unless over?

    transaction do
      alone = [order.enrolls, order.locker_rentals, order.sports_wear_rentals].sum(&:count) == 1
      alone ? order.destroy! : destroy!
    end
    true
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

  # [전체, 남은 것]. 기간으로 판 것은 날짜로 센다.
  def refund_units
    [(end_date - start_date).to_i, (end_date - Date.current).to_i]
  end

  def valid_refund?(refund)
    refund.values.none?(&:negative?) && refund.values.sum.between?(1, refundable)
  end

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
