# 출입통제 서버에 물린 장치(ACU) 하나
class AccessControllerDevice < ApplicationRecord
  belongs_to :access_controller

  validates :send_ip, :dest_ip, format: { with: Resolv::IPv4::Regex }
  validates :device_id, presence: true, length: { maximum: 3 }
end
