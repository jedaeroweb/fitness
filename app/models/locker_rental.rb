class LockerRental < ApplicationRecord
  include Sale

  belongs_to :locker

  scope :active, -> { joins(:order).where(ended_at: nil, enable: true, orders: { enable: true }) }
  scope :overlapping, ->(from, to) { where(start_date: ..to, end_date: from..) }

  # 0 은 "미정"
  normalizes :no, with: ->(no) { no.zero? ? nil : no }

  validate :no_is_available, if: -> { ended_at.nil? && (new_record? || locker_id_changed? || no_changed? || start_date_changed? || end_date_changed?) }

  validate -> { errors.add(:locker, :unused) if locker && !locker.enable }, if: -> { new_record? || locker_id_changed? }

  validate :locker_belongs_to_branch, on: :sale

  def self.for_branch(branch_id)
    active.where(orders: { branch_id: branch_id })
  end

  def status
    return :ended if ended_at
    return :expired if end_date < Date.current

    start_date > Date.current ? :reserved : :using
  end

  def move(locker, no)
    transaction do
      old_product = self.locker.product
      raise ActiveRecord::Rollback unless update(locker: locker, no: no)

      order.order_products.where(product: old_product).update_all(product_id: locker.product_id)
      true
    end || false
  end

  # 종료 처리. 아직 시작하지 않은 예약은 기간을 그대로 두고 취소한다.
  def finish(end_on:, refund: nil)
    reserved = status == :reserved
    errors.clear
    errors.add(:end_date, :invalid) if !reserved && (end_on.nil? || !(start_date..last_end_on).cover?(end_on))
    errors.add(:base, :invalid_refund) if refund && !valid_refund?(refund)
    return false if errors.any?

    transaction do
      self.origin_end_date = end_date
      self.end_date = end_on unless reserved
      self.ended_at = Time.current
      save!
      if refund
        Account.record!(order: order, product: locker.product, category: Account::REFUND, amounts: refund, date: Date.current)
        order.update_columns(last_transaction_date: Date.current, updated_at: Time.current)
      end
    end
    true
  end

  def last_end_on
    [Date.current, end_date].min
  end

  # 남은 날짜만큼 계산한 환불금액(천원 단위)
  def calculated_refund
    total, left = (end_date - start_date).to_i, (end_date - Date.current).to_i
    return 0 unless total.positive? && left.positive?

    [(order.total_payment * left / total).round(-3), order.total_payment].min
  end

  private

  def sold_product
    locker&.product
  end

  def keep_original_price?
    super && !locker_id_changed?
  end

  def valid_refund?(refund)
    refund.values.none?(&:negative?) && refund.values.sum.between?(1, order.total_payment)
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
