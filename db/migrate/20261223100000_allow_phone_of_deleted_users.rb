# 삭제한 회원(enable = false)의 전화번호로 다시 등록할 수 있게, 중복 금지는 지금 있는 회원끼리만 한다.
class AllowPhoneOfDeletedUsers < ActiveRecord::Migration[8.1]
  def up
    remove_index :users, name: 'index_users_on_phone'
    add_index :users, :phone, unique: true, where: 'enable = 1', name: 'index_users_on_phone'
  end

  def down
    remove_index :users, name: 'index_users_on_phone'
    add_index :users, :phone, unique: true, name: 'index_users_on_phone'
  end
end
