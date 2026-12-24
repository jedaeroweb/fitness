# 회원 정보 카드에서 그 자리에서 바로 고치는 항목 하나
class MemberField
  # 항목 => [입력 방식, 이름표가 있는 모델, 속성]
  FIELDS = {
    'name' => [:text, :user, :name], 'unique_number' => [:text, :user_unique_number, :unique_number],
    'phone' => [:tel, :user, :phone], 'birthday' => [:date, :user, :birthday], 'gender' => [:select, :user, :gender],
    'fc' => [:select, :user_fc, :admin_id], 'trainer' => [:select, :user_trainer, :admin_id],
    'registration_date' => [:date, :user, :registration_date],
    'visit_route' => [:select, :user_additional, :visit_route], 'job' => [:select, :user_additional, :job],
    'company' => [:text, :user_additional, :company]
  }.freeze
  REQUIRED = %w[name registration_date].freeze
  ADDITIONAL = %i[visit_route_id job_id company].freeze

  attr_reader :user, :key, :type, :error

  def initialize(user, key)
    @user = user
    @key = key
    @type, @model, @attribute = FIELDS.fetch(key)
  end

  def label
    I18n.t(@attribute, scope: [:activerecord, :attributes, @model])
  end

  def required?
    REQUIRED.include?(key)
  end

  def max_length
    key == 'phone' ? 20 : 60
  end

  # 고르는 항목이면 고른 직원이나 직업, 아니면 적힌 값
  def value
    return (EmployeeField.gender(user.gender) unless user.gender.nil?) if key == 'gender'

    case @model
    when :user then user.public_send(@attribute)
    when :user_fc, :user_trainer then user.public_send(@model)&.admin
    else user.public_send(@model)&.public_send(@attribute)
    end
  end

  # 고를 수 있는 것
  def options
    case key
    when 'fc', 'trainer' then Admin.in_charge(key, user.branch_id)
    when 'gender' then [true, false].map { |id| EmployeeField.gender(id) }
    when 'visit_route' then VisitRoute.where(enable: true).order(:id)
    when 'job' then Job.where(enable: true).order(:id)
    end
  end

  # 비워서 저장하면 없앤다. 틀렸으면 아무것도 바꾸지 않고 error 에 이유를 적는다.
  def update(input)
    input = input.to_s.strip.presence
    picked = pick(input) if type == :select && input
    case @model
    when :user then update_user(picked ? picked.id : input)
    when :user_fc, :user_trainer then user.change_charge(key, picked)
    when :user_unique_number then update_unique_number(input)
    when :user_additional then update_additional(picked ? picked.id : input)
    end
    error.nil?
  end

  private

  def pick(input)
    return options.find(input) unless key == 'gender'

    options.find { |option| option.id.to_s == input } || raise(ActiveRecord::RecordNotFound)
  end

  def update_user(input)
    date = type == :date && input ? Date.iso8601(input) : input
    return @error = blank_message if required? && date.nil?

    user[@attribute] = date
    # 다른 항목이 예전 값이라 틀려 있어도 이 항목은 고칠 수 있어야 한다.
    user.valid?
    check(user, @attribute) { user.save!(validate: false) }
  rescue Date::Error
    @error = message(user, @attribute, :invalid)
  rescue ActiveRecord::RecordNotUnique
    @error = message(user, @attribute, :taken)
    user.restore_attributes
  end

  def update_unique_number(input)
    if input
      record = user.user_unique_number || user.build_user_unique_number
      record.unique_number = input
      record.valid?
      check(record, :unique_number) { record.save! }
    else
      user.user_unique_number&.destroy!
    end
    user.association(:user_unique_number).reset
  end

  # 방문경로, 직업, 회사가 모두 비면 추가정보를 없앤다.
  def update_additional(input)
    column = @attribute == :company ? :company : :"#{@attribute}_id"
    record = user.user_additional || user.build_user_additional
    if (ADDITIONAL - [column]).all? { |name| record[name].blank? } && input.nil?
      record.destroy! if record.persisted?
    else
      record[column] = input
      record.valid?
      check(record, column) { record.save! }
    end
    user.association(:user_additional).reset
  end

  def check(record, attribute)
    @error = record.errors.full_messages_for(attribute).first
    error ? record.restore_attributes : yield
  end

  def blank_message
    message(user, @attribute, :blank)
  end

  def message(record, attribute, type)
    record.errors.full_message(attribute, record.errors.generate_message(attribute, type))
  end
end
