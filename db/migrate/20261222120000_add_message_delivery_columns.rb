class AddMessageDeliveryColumns < ActiveRecord::Migration[8.1]
  def up
    # 알리고에 등록된 발신번호
    add_column :branches, :phone, :string, limit: 20
    # 건당 요금이 8.4원처럼 소수라서 정수로는 차감할 수 없다.
    change_column :branches, :point, :decimal, precision: 12, scale: 1, default: 0, null: false
    # 발송 실패 응답에는 msg_id, msg_type이 없다.
    change_column :message_results, :msg_id, :string, null: true
    change_column :message_results, :msg_type, :string, null: true
    add_column :message_results, :test_mode, :boolean, default: false, null: false
  end

  def down
    remove_column :message_results, :test_mode
    change_column :message_results, :msg_type, :string, null: false
    change_column :message_results, :msg_id, :integer, null: false
    change_column :branches, :point, :integer, default: 0, null: false
    remove_column :branches, :phone
  end
end
