# 과목, 락커의 enable 은 이제 사용/미사용이다. 예전에 삭제(enable = false)한 것이 미사용으로 다시 나오지 않게 상품에 삭제를 표시한다.
class MarkDeletedItemsOnProducts < ActiveRecord::Migration[8.1]
  def up
    %w[courses lockers sports_wears].each do |table|
      execute "UPDATE products SET enable = FALSE WHERE id IN (SELECT product_id FROM #{table} WHERE enable = FALSE)"
    end
  end

  # 상품의 표시는 예전 코드도 삭제로 보므로 그대로 둔다.
  def down
  end
end
