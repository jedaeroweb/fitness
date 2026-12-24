# 역할(roles)은 기본 여섯 가지를 모든 회사가 같이 쓰고, 회사가 만든 역할에는 company_id 가 있다.
# permissions 에는 역할이나 직원의 권한이 기본값과 다른 것만 회사마다 적는다.
class CreatePermissions < ActiveRecord::Migration[8.1]
  def change
    add_reference :roles, :company

    create_table :permissions do |t|
      t.references :company, null: false, index: false
      t.string :subject_type, limit: 20, null: false
      t.bigint :subject_id, null: false
      t.string :feature, limit: 40, null: false
      t.string :action, limit: 10, null: false
      t.boolean :allowed, null: false
      t.timestamps null: false
      t.index %i[company_id subject_type subject_id feature action], unique: true, name: 'index_permissions_on_subject_and_action'
      t.index %i[subject_type subject_id]
    end
  end
end
