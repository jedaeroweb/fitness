class PortCounsels < ActiveRecord::Migration[8.1]
  def change
    # admin_id: 상담자, manager_id: 담당자(FC)
    add_column :counsels, :counsel_type, :string, limit: 1, null: false, default: 'A'
    add_column :counsels, :question_course, :string, limit: 20, null: false, default: 'default'
    add_reference :counsels, :user
    add_reference :counsels, :manager

    # 회원으로 등록하지 않은 상담자
    create_table :temp_users do |t|
      t.references :branch, null: false
      t.references :counsel
      t.string :name, null: false, limit: 60
      t.string :phone, limit: 20
      t.string :email, limit: 60
      t.boolean :gender
      t.date :birthday
      t.date :registration_date, null: false
      t.boolean :enable, null: false, default: true
      t.timestamps
    end

    create_table :counsel_edit_logs do |t|
      t.references :counsel, null: false
      t.references :admin
      t.integer :revision, null: false
      t.text :content
      t.datetime :created_at, null: false
    end

    create_table :counsel_edit_log_fields do |t|
      t.references :counsel_edit_log, null: false
      t.string :field, null: false, limit: 60
      t.text :origin
      t.text :changed_value
    end

    create_table :message_temp_receivers do |t|
      t.references :message, null: false
      t.references :temp_user, null: false
    end
  end
end
