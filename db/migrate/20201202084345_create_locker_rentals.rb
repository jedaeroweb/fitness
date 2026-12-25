class CreateLockerRentals < ActiveRecord::Migration[6.0]
  def change
    create_table :locker_rentals do |t|
      t.references :order, null: false
      t.references :period_type, null: false, default: 1
      t.integer :no
      t.integer :quantity, null: false, default: 1
      t.datetime :start_datetime, precision: 6, null: false
      t.datetime :end_datetime, precision: 6, null: false
      t.boolean :enable, null: false, default: true
      t.timestamps null: false
    end
  end
end
