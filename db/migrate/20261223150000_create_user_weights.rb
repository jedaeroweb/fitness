# 회원의 몸무게. 잴 때마다 한 줄씩 쌓이고 고치지 않으므로 updated_at 이 없다.
class CreateUserWeights < ActiveRecord::Migration[8.1]
  def change
    create_table :user_weights do |t|
      t.references :user, null: false
      t.float :weight, null: false
      t.datetime :created_at, null: false
      t.index [:user_id, :created_at]
    end
  end
end
