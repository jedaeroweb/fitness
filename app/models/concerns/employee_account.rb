# 직원 등록, 수정 화면에서 권한과 로그인 계정(users)을 직원과 함께 저장한다.
module EmployeeAccount
  extend ActiveSupport::Concern

  included do
    has_one :user_admin, dependent: :destroy
    has_one :user, through: :user_admin

    attr_writer :email, :role_id, :unique_number
    attr_accessor :password, :editor

    # 직원의 고유번호도 로그인 계정(users)에 있고, 직원의 전화번호로 만든다.
    after_update -> { fill_card_no(user) }, if: -> { saved_change_to_phone? && user }
    # 퇴사, 휴직으로 바뀌거나 삭제되면 이미 되어 있는 로그인도 끊는다.
    after_update :end_logins, if: -> { (saved_change_to_status? || saved_change_to_enable?) && !working? }

    with_options on: :employee do
      validates :registration_date, presence: true
      validates :commission_rate, numericality: { in: 0..100 }
      validate :role_allowed
      validate :own_status_kept
      validate :account_valid
    end
  end

  def email
    @email.nil? ? user&.email : @email
  end

  def unique_number
    @unique_number.nil? ? user&.user_unique_number&.unique_number : @unique_number
  end

  def role_id
    (@role_id.nil? ? role_admin&.role_id : @role_id).presence&.to_i
  end

  # editor 가 고칠 수 있는 직원인지. 자기보다 높은 권한의 직원은 고칠 수 없다.
  def editable_by?(editor)
    role.nil? || self == editor || role.rank >= editor.role.rank
  end

  # 자기 자신은 삭제할 수 없다.
  def deletable_by?(editor)
    self != editor && editable_by?(editor)
  end

  # 목록에서만 숨기고 판매, 상담, 담당회원 같은 기록은 남긴다.
  def soft_delete
    update_attribute(:enable, false)
  end

  # editor: 저장하는 직원
  def save_employee(attributes, editor:)
    self.editor = editor
    assign_attributes(attributes)
    transaction { (save(context: :employee) && save_role && save_account) || raise(ActiveRecord::Rollback) } || false
  end

  # 정보 카드에서 항목 하나만 고친다. 다른 항목이 예전 값이라 틀려 있어도 이 항목은 고칠 수 있다.
  # 틀렸으면 저장하지 않고 이유를 돌려준다.
  def save_employee_fields(attributes, editor:)
    self.editor = editor
    assign_attributes(attributes)
    valid?(:employee)
    account_changed = attributes.key?(:email)
    names = attributes.keys + (account_changed ? %i[password base] : [])
    error = errors.find { |item| names.include?(item.attribute) }
    return error.full_message if error

    transaction do
      save!(validate: false)
      save_role
      save_account if account_changed
    end
    nil
  end

  private

  def role_changed?
    role_id != role_admin&.role_id
  end

  # 자기 상태를 바꿔서 스스로 로그인이 막히는 일을 막는다.
  def own_status_kept
    errors.add(:status, :own) if self == editor && status_changed?
  end

  def end_logins
    user&.sessions&.destroy_all
  end

  def role_allowed
    return errors.add(:role_id, :blank) if role_id.nil?
    return unless role_changed?
    return errors.add(:role_id, :own) if self == editor

    errors.add(:role_id, :too_high) unless Role.assignable_by(editor).include?(Role.find_by(id: role_id))
  end

  # 이메일을 적으면 그 이메일로 로그인할 수 있다. 계정이 없던 직원은 비워 둬도 된다.
  def account
    return if email.blank? && user.nil?

    @account ||= user || User.new(branch_id: branch_id, name: name)
    @account.assign_attributes({ email: email, password: password.presence }.compact)
    # 비워 두면 회원 폼처럼 그대로 둔다.
    (@account.user_unique_number || @account.build_user_unique_number).unique_number = @unique_number if @unique_number.present?
    @account
  end

  def account_valid
    if email.blank?
      errors.add(:unique_number, :no_account) if user.nil? && @unique_number.present?
      errors.add(:email, :blank) if user || password.present?
      return
    end
    errors.add(:password, :blank) if account.password_digest.blank? && password.blank?
    return if account.valid?

    account.errors.each do |error|
      name = { email: :email, password: :password, 'user_unique_number.unique_number': :unique_number }.fetch(error.attribute, :base)
      errors.add(name, error.type, **error.options.except(:value))
    end
  end

  def fill_card_no(user)
    user.build_card_no(phone)&.save!
  end

  def save_role
    return true unless role_changed?

    # 직원에게 따로 정한 권한은 전 역할을 기준으로 한 것이라 역할이 바뀌면 지운다.
    permissions.delete_all
    (role_admin || build_role_admin).update!(role_id: role_id)
  end

  def save_account
    return true if account.nil?

    created = account.new_record?
    account.save!
    create_user_admin!(user: account) if created
    fill_card_no(account) if created
    # 비밀번호가 바뀌면 다른 곳의 로그인을 끊는다.
    account.sessions.where.not(id: Current.session&.id).destroy_all if password.present?
    true
  end
end
