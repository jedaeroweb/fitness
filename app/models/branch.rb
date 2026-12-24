class Branch < ApplicationRecord
  #translates :title
  validates_presence_of :title
  belongs_to :company, counter_cache: true
  has_one :branch_picture, dependent: :destroy
  has_one :branch_setting, dependent: :destroy
  has_many :admins, dependent: :destroy
  has_many :users, dependent: :destroy
  has_many :product_categories, dependent: :destroy
  has_many :products, dependent: :destroy
  has_many :orders, dependent: :destroy
  has_many :accounts, dependent: :destroy
  has_many :access_controllers, dependent: :destroy

  accepts_nested_attributes_for :branch_picture, allow_destroy: true
  accepts_nested_attributes_for :branch_setting, allow_destroy: true

  # 설정이 없으면 이 지점의 직원이 관리자 화면을 쓸 수 없으므로 현금, 카드 결제로 만들어 둔다.
  def build_default_setting
    build_branch_setting(branch_setting_payments_attributes: [Payment::CASH, Payment::CARD].map { |id| { payment_id: id } })
  end

  # 그룹은 회사의 서비스 등급이 무료가 아니고, 지점에서도 사용으로 해 두었을 때만 쓴다.
  def use_groups?
    company.use_groups? && use_group?
  end

  # 목록에서만 숨기고 직원, 회원, 주문, 정산 기록은 남긴다. 이 지점의 로그인은 끊는다.
  def soft_delete
    transaction do
      update_attribute(:enable, false)
      Session.where(user_id: users.select(:id)).or(Session.where(user_id: UserAdmin.where(admin_id: admins.select(:id)).select(:user_id))).delete_all
    end
  end
end
