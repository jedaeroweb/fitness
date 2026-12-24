# 지점마다 다른 출입통제(IST) MSSQL 서버. humake 의 access_controllers, access_controller_ist 를 옮긴 것이다.
# humake 는 접속 이름(connection)과 클래스(DataPersonXX)만 적었지만, 여기서는 접속 정보를 바로 적는다.
class CreateAccessControllers < ActiveRecord::Migration[8.1]
  def change
    create_table :access_controllers do |t|
      t.references :branch, null: false
      t.string :host, null: false
      t.integer :port, null: false, default: 1433
      t.string :database, limit: 60, null: false, default: 'ISTDB'
      t.string :username, limit: 60, null: false
      t.string :password, limit: 510, null: false
      t.string :access_right, limit: 3, null: false, default: '000'
      t.boolean :enable, null: false, default: true
      t.datetime :last_synced_at
      t.string :last_error
      t.timestamps null: false
    end

    create_table :access_controller_devices do |t|
      t.references :access_controller, null: false
      t.string :send_ip, limit: 15, null: false
      t.string :dest_ip, limit: 15, null: false
      t.string :device_id, limit: 3, null: false, default: '001'
      t.boolean :enable, null: false, default: true
      t.timestamps null: false
    end
  end
end
