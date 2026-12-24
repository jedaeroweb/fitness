# 직원 정보 카드에서 그 자리에서 바로 고치는 항목 하나. 화면은 회원(MemberField)과 같이 쓰고, 검증과 저장은 직원 폼과 같다.
class EmployeeField
  FIELDS = { 'name' => :text, 'phone' => :tel, 'unique_number' => :text, 'birthday' => :date, 'gender' => :select, 'registration_date' => :date, 'status' => :select,
             'role_id' => :select, 'duties' => :select, 'commission_rate' => :number, 'email' => :email }.freeze
  REQUIRED = %w[name registration_date status role_id commission_rate email].freeze
  LABELS = { 'duties' => 'employees.duties', 'email' => 'employees.account', 'unique_number' => 'activerecord.attributes.user_unique_number.unique_number' }.freeze
  # 자기 것은 바꿀 수 없는 항목
  NOT_OWN = %w[status role_id].freeze
  DUTIES = { 'fc' => %i[is_fc], 'trainer' => %i[is_trainer], 'both' => %i[is_fc is_trainer] }.freeze

  # 직원, 직업처럼 고를 수 있는 것
  Choice = Data.define(:id, :title)

  def self.gender(id)
    Choice.new(id: id, title: I18n.t(id ? :male : :female))
  end

  attr_reader :admin, :key, :type, :error

  def initialize(admin, key, editor:)
    @admin = admin
    @key = key
    @editor = editor
    @type = FIELDS.fetch(key)
  end

  def label
    LABELS.key?(key) ? I18n.t(LABELS[key]) : Admin.human_attribute_name(key)
  end

  def required?
    REQUIRED.include?(key)
  end

  def max_length
    key == 'phone' ? 20 : 60
  end

  # 고유번호는 로그인 계정(users)에 있어서 계정이 없으면 넣을 수 없다.
  def editable?
    return false if key == 'unique_number' && admin.user.nil?

    admin.enable? && admin.editable_by?(@editor) && !(NOT_OWN.include?(key) && admin == @editor)
  end

  def value
    case key
    when 'role_id' then admin.role
    when 'gender' then self.class.gender(admin.gender) unless admin.gender.nil?
    when 'status' then choice(admin.status)
    when 'duties'
      duty = DUTIES.key(DUTIES['both'].select { |name| admin.public_send(name) })
      choice(duty) if duty
    else admin.public_send(key)
    end
  end

  def options
    case key
    when 'role_id' then Role.assignable_by(@editor)
    when 'gender' then [true, false].map { |id| self.class.gender(id) }
    when 'status' then Admin::STATUSES.map { |id| choice(id) }
    when 'duties' then DUTIES.keys.map { |id| choice(id) }
    end
  end

  # 비워서 저장하면 없앤다. 틀렸으면 아무것도 바꾸지 않고 error 에 이유를 적는다.
  def update(input)
    input = input.to_s.strip.presence
    return fail_with(:blank) if input.nil? && required?

    if key == 'unique_number'
      raise ActiveRecord::RecordNotFound if admin.user.nil?

      @error = admin.user.change_unique_number(input)
      return error.nil?
    end

    picked = options.find { |option| option.id.to_s == input } || raise(ActiveRecord::RecordNotFound) if type == :select && input
    @error = admin.save_employee_fields(attributes(input, picked), editor: @editor)
    error.nil?
  rescue Date::Error
    fail_with(:invalid)
  end

  private

  def attributes(input, picked)
    return DUTIES['both'].index_with { |name| picked ? DUTIES[picked.id].include?(name) : false } if key == 'duties'

    { key.to_sym => type == :select ? picked&.id : (type == :date && input ? Date.iso8601(input) : input) }
  end

  def choice(id)
    title = case key
            when 'status' then I18n.t("employees.work_statuses.#{id}")
            when 'duties' then DUTIES[id].map { |name| I18n.t(name) }.join(', ')
            end
    Choice.new(id: id, title: title)
  end

  def fail_with(type)
    name = key.to_sym
    @error = admin.errors.full_message(name, admin.errors.generate_message(name, type))
    false
  end
end
