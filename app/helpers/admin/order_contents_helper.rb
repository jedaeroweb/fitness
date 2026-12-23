module Admin::OrderContentsHelper
  def order_memo_title(order_content)
    t(order_content.order.locker_rentals.any? ? 'memos.locker_rental' : 'memos.enroll')
  end

  # "김회원 · 헬스 3개월"
  def order_memo_name(order_content)
    order = order_content.order
    [order.user&.name, order.products.map(&:title).join(', ').presence].compact.join(' · ')
  end
end
