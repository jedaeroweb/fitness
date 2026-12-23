class CreateAdmins < ActiveRecord::Migration[6.0]
  def change
    create_table :admins do |t|
      t.references :branch, null: false
      t.string :name, null: false, limit: 60
      t.date :birthday
      t.string :phone
      t.boolean :gender
      t.boolean :is_fc, null: false, default: 0
      t.boolean :is_trainer, null: false, default: 0
      t.float :commission_rate, null: false, default: 0
      t.date :registration_date, null: false
      t.string :status, null: false, limit: 1, default: 'H'
      t.boolean :enable, null: false, default: true
      t.timestamps null: false
      # SQLite 에는 ENUM 이 없어서 CHECK 제약으로 값을 제한한다.
      t.check_constraint "status IN ('H', 'R', 'L')", name: 'admins_status_check'
    end
  end
end
