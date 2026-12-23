class CreateReservations < ActiveRecord::Migration[8.1]
  def up
    # humake 의 reservations, reservation_users, reservation_contents 를 하나로 합쳤다. (예약 하나에 회원은 항상 한 명이다)
    create_table :reservations do |t|
      t.references :branch, null: false
      t.references :user, null: false
      t.references :manager
      t.references :enroll
      t.string :reservation_type, null: false, default: 'PT', limit: 10
      t.datetime :start_time, null: false
      t.datetime :end_time, null: false
      t.integer :progress_time, null: false, default: 50
      t.string :status, null: false, default: 'waiting', limit: 10
      t.datetime :completed_at
      t.integer :commission
      t.text :content
      t.boolean :enable, null: false, default: true
      t.timestamps
      t.index [:branch_id, :start_time]
    end

    # 횟수로 쓰는 과목(PT)의 단위
    execute("INSERT INTO period_types (id, title, enable, created_at, updated_at) SELECT 4, 'count', #{quoted_true}, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP " \
            'WHERE EXISTS (SELECT 1 FROM period_types WHERE id = 3) AND NOT EXISTS (SELECT 1 FROM period_types WHERE id = 4)')
  end

  def down
    drop_table :reservations
    execute('DELETE FROM period_types WHERE id = 4')
  end
end
