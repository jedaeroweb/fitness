class Admin < ApplicationRecord
  include EmployeeAccount
  include PersonSearch

  WORKING = 'H'.freeze
  # H 재직, R 퇴사, L 휴직
  STATUSES = [WORKING, 'R', 'L'].freeze

  after_initialize :default_values
  validates_length_of :name, within: 1..60
  validates :status, inclusion: { in: STATUSES }

  belongs_to :branch, counter_cache: true
  has_one :admin_picture, -> { order id: :desc }, dependent: :destroy
  has_one :role_admin
  has_one :role, through: :role_admin
  has_many :permissions, as: :subject, dependent: :delete_all
  has_many :admin_login_log, dependent: :destroy
  has_many :admin_contents, dependent: :destroy

  accepts_nested_attributes_for :role_admin, :allow_destroy => true
  accepts_nested_attributes_for :admin_picture, :allow_destroy => true
  accepts_nested_attributes_for :admin_contents, :allow_destroy => true, reject_if: ->(c) { c[:id].blank? && c[:content].blank? }

  # 회원의 담당FC(fc), 담당강사(trainer)로 고를 수 있는 그 지점의 직원
  def self.in_charge(kind, branch_id)
    where(branch_id: branch_id, enable: true, { 'fc' => :is_fc, 'trainer' => :is_trainer }.fetch(kind) => true).order(:name, :id)
  end

  # 설정(지점, 직업, 방문경로)은 최고관리자와 센터관리자만 쓴다.
  def settings_manager?
    role?(:super_administrator) || role?(:administrator)
  end

  # 왼쪽 아래의 "지점 이동"으로 옮겨 갈 수 있는 지점. 회사의 서비스 등급이 되는 최고관리자만 쓴다.
  def switchable_branches
    return Branch.none unless role?(:super_administrator) && ServiceLevel::BRANCH_SWITCH_IDS.include?(branch.company.service_level_id)

    Branch.where(company_id: branch.company_id, enable: true).order(:id)
  end

  # 로그인할 수 없는 이유. 로그인할 수 있으면 nil
  def login_block
    return 'deleted' unless enable?
    return status unless status == WORKING

    'branch_deleted' unless [branch, user&.branch].compact.all?(&:enable?)
  end

  # 퇴사, 휴직했거나 삭제된 직원, 삭제된 지점의 직원은 로그인할 수 없다.
  def working?
    login_block.nil?
  end

  def role?(role)
    self.role&.role == role.to_s
  end

  private

  def default_values
    self.registration_date ||= Date.today
  end
end
