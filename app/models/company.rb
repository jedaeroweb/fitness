class Company < ApplicationRecord
  validates_presence_of :title
  validates_length_of :title, maximum: 60
  belongs_to :service_level, optional: true
  belongs_to :requested_service_level, class_name: 'ServiceLevel', optional: true
  has_many :branches
  has_many :company_pictures, dependent: :destroy
  has_one :company_picture, -> { where(enable: true).order(id: :desc) }

  # 그룹을 쓸 수 있는 서비스 등급인지. 실제로 쓰는지는 지점마다 정한다(Branch#use_groups?).
  def use_groups?
    service_level_id != ServiceLevel::FREE_ID
  end

  # 신청한 유료 상품을 적용한다. 신청이 없으면 false
  def approve_requested_plan
    return false unless requested_service_level

    update!(service_level: requested_service_level, requested_service_level: nil)
  end

  def picture
    company_picture&.picture
  end

  # 회사정보 화면의 저장. 새 이미지를 올리면 전의 것은 지운다. 잘못된 것이 있으면 아무것도 바꾸지 않는다.
  def update_info(title:, picture: nil, remove_picture: nil)
    self.title = title
    new_picture = CompanyPicture.new(company: self, picture: picture) if picture.present?
    valid?
    errors.add(:picture, :invalid_file) if new_picture&.invalid?
    return false if errors.any?

    transaction do
      save!
      company_pictures.destroy_all if new_picture || remove_picture == '1'
      new_picture&.save!
    end
    true
  end
end
