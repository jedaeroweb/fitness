class Payment < ApplicationRecord
  CASH = 1
  CARD = 2

  has_many :branches_payments
  has_many :accounts_products
  has_many :accounts, :through => :accounts_products
end
