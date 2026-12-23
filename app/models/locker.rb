class Locker < ApplicationRecord
  include CatalogItem

  has_many :locker_rentals
  has_many :locker_breakdowns, dependent: :destroy

  validates :quantity, numericality: { only_integer: true, in: 1..2000 }
  validates :start_no, numericality: { only_integer: true, greater_than: 0 }

  validates :order_no, numericality: { only_integer: true }

  # 쓰고 있는 회원이 있으면 락커 현황에서 사라지지 않게 막는다.
  def hide
    return product.hide unless locker_rentals.active.exists?

    errors.add(:base, :in_use)
    false
  end

  def numbers
    start_no..(start_no + quantity - 1)
  end

  # 기간 안에 쓸 수 없는 번호와 이유. { 3 => :using, 5 => :breakdown }
  def unavailable_numbers(from, to, except: nil)
    rentals = locker_rentals.active.where.not(no: nil)
    rentals = rentals.where.not(id: except.id) if except&.id
    rentals = rentals.overlapping(from, to) if from && to
    rentals.pluck(:no).index_with { :using }.merge(locker_breakdowns.pluck(:no).index_with { :breakdown })
  end
end
