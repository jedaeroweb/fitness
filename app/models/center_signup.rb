# 운영자의 가입. 무료 등급의 회사, 지점, 최고관리자와 로그인 계정을 한 번에 만든다.
# 유료 상품을 고르면 신청만 남기고, 확인될 때까지는 무료로 쓴다(Company#approve_requested_plan).
class CenterSignup
  include ActiveModel::Model
  include ActiveModel::Attributes

  attribute :center, :string
  attribute :name, :string
  attribute :email, :string
  attribute :password, :string
  attribute :plan, :string, default: 'free'

  attr_reader :user
  # SNS로 가입하면 { 'provider', 'uid' }. 비밀번호 없이 SNS로만 로그인한다.
  attr_accessor :oauth

  validates :center, presence: true, length: { maximum: 60 }
  validates :email, presence: true, length: { maximum: 60 }
  # 빈 비밀번호는 has_secure_password가 조용히 무시하므로 직접 막는다.
  validates :password, presence: true, unless: :oauth
  validates :plan, inclusion: { in: ServiceLevel::PLANS.values }
  validate :user_valid

  def paid_plan?
    plan != 'free'
  end

  def save
    build_user
    return false unless valid?

    ApplicationRecord.transaction do
      user.save!
      admin = Admin.create!(branch: user.branch, name: name, role_admin_attributes: { role: Role.find_by!(role: 'super_administrator', company_id: nil) })
      UserAdmin.create!(user: user, admin: admin)
      UserAuthentication.link!(user, oauth['provider'], oauth['uid']) if oauth
    end
    user.reload
    true
  rescue ActiveRecord::RecordNotUnique
    # 같은 이메일로 동시에 가입했다.
    errors.add(:email, :taken)
    false
  end

  private

  def build_user
    company = Company.new(title: center, service_level_id: ServiceLevel::FREE_ID,
                          requested_service_level_id: (ServiceLevel::PLANS.key(plan) if paid_plan?))
    branch = Branch.new(title: center, company: company).tap(&:build_default_setting)
    @user = User.new(branch: branch, name: name, email: email, password: (password unless oauth))
  end

  def user_valid
    return if user.valid?

    user.errors.each { |error| errors.add(error.attribute, error.message) if %i[name email password].include?(error.attribute) }
  end
end
