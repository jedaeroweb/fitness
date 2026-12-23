# MySQL 은 조건이 붙은 인덱스(where)를 몰라서 삭제한 회원의 전화번호까지 중복으로 막는다. 두 DB 에서 같은 뜻인 식 인덱스로 바꾼다.
class MakePhoneIndexWorkOnMysql < ActiveRecord::Migration[8.1]
  def up
    remove_index :users, name: 'index_users_on_phone'
    add_index :users, '(CASE WHEN enable = 1 THEN phone END)', unique: true, name: 'index_users_on_phone'
  end

  def down
    remove_index :users, name: 'index_users_on_phone'
    add_index :users, :phone, unique: true, where: 'enable = 1', name: 'index_users_on_phone'
  end
end
