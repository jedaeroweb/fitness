class User < ApplicationRecord
  include PersonSearch

  after_initialize :default_values

  # 담당 직원의 종류와 그 관계
  CHARGES = { 'fc' => :user_fc, 'trainer' => :user_trainer }.freeze

  # 관리자가 비밀번호 없이 회원을 등록하므로 has_secure_password의 기본 검증은 쓰지 않는다.
  has_secure_password validations: false
  include LegacyPepperPassword

  # JSON으로 내보내면 안 되는 컬럼
  PRIVATE_ATTRIBUTES = %w[password_digest remember_created_at sign_in_count current_sign_in_at last_sign_in_at current_sign_in_ip last_sign_in_ip].freeze

  attr_accessor :current_password
  normalizes :email, with: ->(email) { email.strip.downcase }
  # 빈 번호를 ''로 저장하면 번호가 없는 회원끼리 겹친 것으로 본다.
  normalizes :phone, with: ->(phone) { phone.strip.presence }

  # 이름 길이
  validates_length_of :name, within: 1..60

  # 이메일: 값이 있으면만 format/uniqueness 검사
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validates_uniqueness_of :email, allow_nil: true

  # 전화번호: 값이 있으면만 유니크. 삭제한 회원의 번호는 다시 쓸 수 있다.
  validates_uniqueness_of :phone, allow_blank: true, conditions: -> { where(enable: true) }, if: :enable?

  validates_length_of :phone, maximum: 20

  # 비밀번호: 값이 있으면만 길이/confirmation 검사
  validates_length_of :password, within: 5..72, allow_blank: true
  validates_confirmation_of :password, allow_blank: true

  belongs_to :branch, counter_cache: true
  has_one :user_fc, dependent: :destroy
  has_one :user_trainer, dependent: :destroy
  has_one :user_admin, dependent: :destroy
  has_one :admin, through: :user_admin
  has_one :user_additional, dependent: :destroy
  has_one :user_picture, -> { order id: :desc }, dependent: :destroy
  has_one :user_group, dependent: :destroy
  has_one :user_unique_number, dependent: :destroy
  has_one :group, through: :user_group
  has_one :user_height, dependent: :destroy
  has_many :user_weights, dependent: :destroy
  has_many :sessions, dependent: :destroy
  has_many :orders, dependent: :nullify
  has_many :accounts, dependent: :nullify
  has_many :user_contents, dependent: :destroy
  has_many :reservations, dependent: :destroy
  has_many :user_authentications, dependent: :destroy
  has_many :user_stops, dependent: :destroy
  has_many :user_stop_requests, dependent: :destroy

  accepts_nested_attributes_for :user_fc, allow_destroy: true, update_only: true
  accepts_nested_attributes_for :user_trainer, allow_destroy: true, update_only: true
  accepts_nested_attributes_for :user_additional, allow_destroy: true, update_only: true
  accepts_nested_attributes_for :user_picture, allow_destroy: true, :reject_if => lambda { |c| c[:picture].blank? }
  accepts_nested_attributes_for :user_group, allow_destroy: true, update_only: true
  accepts_nested_attributes_for :user_contents, allow_destroy: true, :reject_if => lambda { |c| c[:content].blank? }
  # update_only 가 없으면 저장에 실패해도 전의 번호가 지워진다.
  accepts_nested_attributes_for :user_unique_number, allow_destroy: true, update_only: true, :reject_if => lambda { |c| c[:unique_number].blank? }
  accepts_nested_attributes_for :user_authentications, allow_destroy: true

  # 출입통제 서버의 이름을 고치고, 삭제한 회원의 카드를 막는다. 지점을 옮겼으면 전 지점의 카드도 막는다.
  after_update -> { AccessController.sync_later(self, branch_ids: [branch_id, branch_id_before_last_save]) },
               if: -> { saved_change_to_name? || saved_change_to_enable? || saved_change_to_branch_id? }

  # 고유번호를 적지 않고 전화번호를 넣으면 전화번호로 만든다. 번호를 일부러 지운 회원에게 다시 생기지 않게 이때만 한다.
  before_save -> { build_card_no(phone) }, if: -> { new_record? || will_save_change_to_phone? }

  # 직원의 로그인 계정을 뺀 회원. 삭제된 직원의 계정은 회원으로 본다(그래야 회원 목록에서 지울 수 있다).
  scope :members, -> { where.not(id: UserAdmin.joins(:admin).where(admins: { enable: true }).select(:user_id)) }

  # 첫 화면의 체험용 계정
  def demo?
    email == Demo::EMAIL
  end

  # 고유번호가 없으면 전화번호로 만든다. 저장은 하지 않는다. 고유번호를 쓰지 않는 지점이면 만들지 않는다.
  def build_card_no(phone)
    return if user_unique_number || !branch.branch_setting&.use_unique_number

    number = UserUniqueNumber.generate(branch_id, phone)
    build_user_unique_number(unique_number: number) if number
  end

  # 고유번호 하나만 바꾼다. number 가 nil 이면 없앤다. 틀렸으면 저장하지 않고 이유를 돌려준다.
  def change_unique_number(number)
    if number
      record = user_unique_number || build_user_unique_number
      record.unique_number = number
      record.valid?
      error = record.errors.full_messages_for(:unique_number).first
      record.save! unless error
    else
      user_unique_number&.destroy!
    end
    association(:user_unique_number).reset
    error
  end

  # 목록에서만 숨기고 결제, 수강, 메모 같은 기록은 남긴다.
  # 직원의 로그인 계정으로 쓰는 회원은 삭제하지 않는다. 직원이 먼저 삭제됐으면 삭제할 수 있다.
  def soft_delete
    return false if user_admin&.admin&.enable?

    update_attribute(:enable, false)
  end

  # 담당FC 나 담당강사 하나만 바꾼다. admin 이 nil 이면 담당을 없앤다.
  def change_charge(kind, admin)
    name = CHARGES.fetch(kind)
    if admin
      (public_send(name) || public_send("build_#{name}")).update!(admin: admin)
    else
      public_send(name)&.destroy!
    end
    association(name).reset
  end

  # 담당FC를 비워서 저장하면 담당을 없앤다.
  def user_fc_attributes=(attributes)
    super(attributes.merge(_destroy: attributes[:admin_id].blank?))
  end

  # 담당강사도 마찬가지
  def user_trainer_attributes=(attributes)
    super(attributes.merge(_destroy: attributes[:admin_id].blank?))
  end

  # 그룹을 비워서 저장하면 그룹에서 뺀다.
  def user_group_attributes=(attributes)
    super(attributes.merge(_destroy: attributes[:group_id].blank?))
  end

  # 추가정보(방문경로, 직업, 회사)는 모두 비워서 저장하면 없앤다.
  def user_additional_attributes=(attributes)
    # 빈 값을 먼저 넣고 지우면 방문경로, 직업의 사용수가 줄지 않으므로 지울 때는 값을 넣지 않는다.
    empty = attributes.values_at(:visit_route_id, :job_id, :company).all?(&:blank?)
    super(empty ? { _destroy: true } : attributes)
  end

  def serializable_hash(options = nil)
    options = options.to_h.symbolize_keys
    options[:except] = Array(options[:except]).map(&:to_s) | PRIVATE_ATTRIBUTES
    super(options)
  end

  private

  def default_values
    self.registration_date ||= Date.today
  end
end
