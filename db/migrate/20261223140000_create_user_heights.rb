# 회원의 키. 회원마다 하나만 있다.
class CreateUserHeights < ActiveRecord::Migration[8.1]
  def change
    create_table :user_heights do |t|
      t.references :user, null: false, index: { unique: true }
      t.float :height, null: false
      t.boolean :enable, null: false, default: true
      t.timestamps null: false
    end
  end
end
