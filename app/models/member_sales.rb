# 회원 목록에서 회원마다 대표로 보여줄 수강이나 락커 대여
class MemberSales
  RANKS = { using: 2, reserved: 1 }.freeze

  def initialize(branch_id, users)
    ids = users.map(&:id)
    @enrolls = by_user(Enroll.for_branch(branch_id).where(orders: { user_id: ids }).preload(order: [:order_end, { order_products: :product }]))
    @rentals = by_user(LockerRental.for_branch(branch_id).where(orders: { user_id: ids }).preload(locker: :product, order: :order_end))
  end

  # 이용 중인 것, 예약한 것, 지난 것 순서. 수강이 하나도 없을 때만 락커
  def main(user)
    (@enrolls[user.id] || @rentals[user.id])&.first
  end

  # 대표 말고 아직 끝나지 않은 것
  def others(user)
    [*@enrolls[user.id], *@rentals[user.id]].select { |sale| RANKS.key?(sale.status) } - [main(user)]
  end

  def self.title(sale)
    return sale.order.order_products.map { |line| line.product.title }.join(', ') if sale.is_a?(Enroll)

    [sale.locker.title, (I18n.t('check_ins.locker_no', no: sale.no) if sale.no)].compact.join(' ')
  end

  private

  def by_user(sales)
    sales.group_by { |sale| sale.order.user_id }.transform_values do |list|
      list.sort_by { |sale| [-RANKS.fetch(sale.status, 0), -sale.end_date.jd, -sale.id] }
    end
  end
end
