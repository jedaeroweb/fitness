class LockerRental < ApplicationRecord
  include Sale

  belongs_to :locker

  # 직원이 종료하기 전까지는 종료일이 지나도 그 번호를 차지한다.
  scope :active, -> { not_closed.joins(:order).where(enable: true, orders: { enable: true }) }
  scope :overlapping, ->(from, to) { where(start_datetime: ..to.end_of_day, end_datetime: from.beginning_of_day..) }

  # 0 은 "미정"
  normalizes :no, with: ->(no) { no.zero? ? nil : no }

  validate :no_is_available, if: -> { (new_record? || locker_id_changed? || no_changed? || start_datetime_changed? || end_datetime_changed?) && !(end_datetime && closed?) }

  validate -> { errors.add(:locker, :unused) if locker && !locker.enable }, if: -> { new_record? || locker_id_changed? }

  validate :locker_belongs_to_branch, on: :sale

  def self.for_branch(branch_id)
    active.where(orders: { branch_id: branch_id })
  end

  # 끝난 뒤 종료 기록이 없는 대여는 만료일 뿐이다. 종료한 뒤 기간을 다시 늘렸으면 그 기록은 보지 않는다.
  def self.not_closed
    finished = OrderEnd.where(OrderEnd.arel_table[:order_id].eq(arel_table[:order_id])).where(OrderEnd.arel_table[:change_end_datetime].gteq(arel_table[:end_datetime]))
    not_ended.or(where.not(finished.arel.exists))
  end

  def closed?
    ended? && order.present? && order.order_ends.any? { |record| record.change_end_datetime >= end_datetime }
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
