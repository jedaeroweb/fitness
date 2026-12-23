class PortLockerRentals < ActiveRecord::Migration[8.1]
  def up
    add_column :locker_rentals, :locker_id, :integer
    # 종료 처리한 시각과, 종료하면서 바꾸기 전의 종료일
    add_column :locker_rentals, :ended_at, :datetime
    add_column :locker_rentals, :origin_end_date, :date
    add_index :locker_rentals, [:locker_id, :no]
    execute <<~SQL
      UPDATE locker_rentals SET locker_id = (
        SELECT MIN(lockers.id) FROM lockers
        INNER JOIN order_products ON order_products.product_id = lockers.product_id
        WHERE order_products.order_id = locker_rentals.order_id
      )
    SQL

    create_table :locker_breakdowns do |t|
      t.integer :locker_id, null: false
      t.integer :no, null: false
      t.string :description, limit: 200
      t.timestamps
    end
    add_index :locker_breakdowns, [:locker_id, :no], unique: true
  end

  def down
    drop_table :locker_breakdowns
    remove_index :locker_rentals, [:locker_id, :no]
    remove_columns :locker_rentals, :locker_id, :ended_at, :origin_end_date
  end
end
