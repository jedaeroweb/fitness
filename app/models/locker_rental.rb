class LockerRental < ApplicationRecord
  include Sale

  belongs_to :locker

  # 종료하기 전까지는 종료일이 지나도 그 번호를 차지한다.
  scope :active, -> { not_ended.joins(:order).where(enable: true, orders: { enable: true }) }
  scope :overlapping, ->(from, to) { where(start_date: ..to, end_date: from..) }

  # 0 은 "미정"
  normalizes :no, with: ->(no) { no.zero? ? nil : no }

  validate :no_is_available, if: -> { !ended? && (new_record? || locker_id_changed? || no_changed? || start_date_changed? || end_date_changed?) }

  validate -> { errors.add(:locker, :unused) if locker && !locker.enable }, if: -> { new_record? || locker_id_changed? }

  validate :locker_belongs_to_branch, on: :sale

  def self.for_branch(branch_id)
    active.where(orders: { branch_id: branch_id })
  end

  def move(locker, no)
    transaction do
      old_product = self.locker.product
      raise ActiveRecord::Rollback unless update(locker: locker, no: no)

      order.order_products.where(product: old_product).update_all(product_id: locker.product_id)
      true
    end || false
  end

  private

  def sold_product
    locker&.product
  end

  def keep_original_price?
    super && !locker_id_changed?
  end

  def no_is_available
    return if locker.nil? || start_date.nil? || end_date.nil?
    return (errors.add(:no, :select) unless locker.use_not_set?) if no.nil?
    return errors.add(:no, :invalid) unless locker.numbers.cover?(no)

    reason = locker.unavailable_numbers(start_date, end_date, except: self)[no]
    errors.add(:no, reason, no: no) if reason
  end

  def locker_belongs_to_branch
    errors.add(:locker, :invalid) if locker && locker.product.branch_id != order.branch_id
  end
end
