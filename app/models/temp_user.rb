# 상담만 받고 회원으로 등록하지 않은 사람
class TempUser < ApplicationRecord
  validates :name, presence: true, length: { maximum: 60 }
  belongs_to :branch
  belongs_to :counsel, optional: true
  has_many :message_temp_receivers, dependent: :destroy

  before_validation { self.registration_date ||= Date.current }
end
