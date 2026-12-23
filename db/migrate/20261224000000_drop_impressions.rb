# 조회수를 세던 impressionist gem 을 없애서 쓰지 않는 테이블을 지운다.
class DropImpressions < ActiveRecord::Migration[8.1]
  def up
    drop_table :impressions, if_exists: true
  end

  def down
    create_table :impressions do |t|
      t.string :impressionable_type
      t.integer :impressionable_id
      t.integer :user_id
      t.string :controller_name
      t.string :action_name
      t.string :view_name
      t.string :request_hash
      t.string :ip_address
      t.string :session_hash
      t.text :message
      t.text :referrer
      t.text :params
      t.timestamps
      t.index [:controller_name, :action_name, :ip_address], name: :controlleraction_ip_index
      t.index [:controller_name, :action_name, :request_hash], name: :controlleraction_request_index
      t.index [:controller_name, :action_name, :session_hash], name: :controlleraction_session_index
      t.index [:impressionable_type, :impressionable_id, :ip_address], name: :poly_ip_index
      t.index [:impressionable_type, :impressionable_id, :params], name: :poly_params_request_index
      t.index [:impressionable_type, :impressionable_id, :request_hash], name: :poly_request_index
      t.index [:impressionable_type, :impressionable_id, :session_hash], name: :poly_session_index
      t.index [:impressionable_type, :message, :impressionable_id], name: :impressionable_type_message_index
      t.index [:user_id], name: :index_impressions_on_user_id
    end
  end
end
