# 회사 로고. 있으면 관리자 화면 왼쪽 위의 회사 이름 옆에 나온다.
class CreateCompanyPictures < ActiveRecord::Migration[8.1]
  def change
    create_table :company_pictures do |t|
      t.references :company, null: false
      t.string :picture, null: false
      t.boolean :enable, null: false, default: true
      t.timestamps null: false
    end
  end
end
