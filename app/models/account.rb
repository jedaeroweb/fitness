class Account < ApplicationRecord
  # account_categories 의 구입, 환불
  PURCHASE = 1
  REFUND = 3

  # 환불은 빼는 금액
  NET = 'CASE WHEN accounts.income = 1 THEN accounts.account ELSE -accounts.account END'.freeze

  before_save :default_values
  belongs_to :account_category, counter_cache: true
  belongs_to :branch, counter_cache: true
  belongs_to :user, counter_cache: true
  has_many :account_orders, dependent: :destroy
  has_many :account_products, dependent: :destroy
  has_many :account_payments, dependent: :destroy
  has_many :orders, through: :account_orders
  has_many :products, through: :account_products
  has_many :payments, through: :account_payments

  scope :sales, ->(branch_id, period) { where(branch_id: branch_id, enable: true, transaction_date: period) }

  # 주문의 입금/환불을 결제방법별로 한 건씩 남긴다. amounts: { Payment::CASH => 1000 }
  def self.record!(order:, product:, category:, amounts:, date:)
    amounts.each do |payment_id, amount|
      next unless amount.to_i.positive?

      account = create!(branch_id: order.branch_id, user_id: order.user_id, account_category_id: category, transaction_date: date,
                        income: category == REFUND ? 0 : 1, account: amount)
      account.account_orders.create!(order: order)
      account.account_products.create!(product: product)
      account.account_payments.create!(payment_id: payment_id)
    end
  end

  def net
    income == 1 ? account : -account
  end

  def cash
    paid_by(Payment::CASH)
  end

  def card
    paid_by(Payment::CARD)
  end

  private

  # 결제방법마다 정산이 한 건씩 있다.
  def paid_by(payment_id)
    account_payments.any? { |paid| paid.payment_id == payment_id } ? account : 0
  end

  def default_values
    self.transaction_date ||= Date.today
  end
end
