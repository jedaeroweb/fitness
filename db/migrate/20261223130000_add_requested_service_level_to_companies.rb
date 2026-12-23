# 가입할 때 신청한 유료 상품. 운영사가 확인하면 service_level_id 로 옮기고 비운다.
class AddRequestedServiceLevelToCompanies < ActiveRecord::Migration[8.1]
  def change
    add_reference :companies, :requested_service_level, null: true
  end
end
