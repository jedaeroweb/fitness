class Counsel < ApplicationRecord
  TITLE_LENGTH = 26

  # 전화, 방문
  TYPES = %w[A E].freeze
  # 회원권, PT
  QUESTION_COURSES = %w[default pt].freeze
  SEARCH_PARAMS = %i[search_type manager no_manager counsel_type complete question_course start_date end_date date_p search_field search_word].freeze
  LOG_FIELDS = %w[user_name user_phone counsel_type question_course admin_id manager_id registered_date complete content].freeze

  belongs_to :branch
  # 상담자
  belongs_to :admin, :optional => true
  # 담당자
  belongs_to :manager, class_name: 'Admin', optional: true
  # 회원이면 user, 아니면 temp_user
  belongs_to :user, optional: true
  has_one :temp_user, dependent: :destroy
  has_many :counsel_edit_logs, dependent: :destroy
  has_one :counsel_content, :foreign_key => :id, :dependent => :destroy, inverse_of: :counsel
  accepts_nested_attributes_for :counsel_content, :allow_destroy => true, :update_only => true

  attr_writer :user_name, :user_phone
  attr_accessor :change_content, :change_content_required

  before_validation :set_title
  validates :registered_date, presence: true
  validates :counsel_type, inclusion: { in: TYPES }
  validates :question_course, inclusion: { in: QUESTION_COURSES }
  validates :user_name, presence: true, length: { maximum: 60 }, if: :person_required?
  validates :user_phone, presence: true, length: { in: 2..15, allow_blank: true }, if: :person_required?
  validates :change_content, presence: true, if: :change_content_required
  validate :people_belong_to_branch

  after_save :sync_temp_user

  def self.search(params)
    scope = where(enable: true)
    return scope.search_field(params[:search_field], params[:search_word]) if params[:search_type] == 'field'

    scope = scope.where(complete: params[:complete] == '1') if %w[0 1].include?(params[:complete])
    scope = scope.where(counsel_type: params[:counsel_type]) if params[:counsel_type].present?
    scope = scope.where(question_course: params[:question_course]) if params[:question_course].present?
    if params[:no_manager].present?
      scope = scope.where(manager_id: nil)
    elsif params[:manager].present?
      scope = scope.where(manager_id: params[:manager])
    end
    from, to = parse_date(params[:start_date]), parse_date(params[:end_date])
    scope = scope.where(registered_date: from..) if from
    scope = scope.where(registered_date: ..to) if to
    scope
  end

  def self.search_field(field, word)
    word = word.to_s.strip
    return all if word.blank? || !%w[name phone].include?(field)

    word = word.delete('-') if field == 'phone'
    columns = %w[users temp_users].map { |table| field == 'phone' ? "REPLACE(#{table}.phone, '-', '')" : "#{table}.name" }
    pattern = "%#{sanitize_sql_like(word)}%"
    escape = "ESCAPE #{connection.quote('\\')}"
    left_joins(:user, :temp_user).where(columns.map { |column| "#{column} LIKE :word #{escape}" }.join(' OR '), word: pattern)
  end

  def self.parse_date(value)
    Date.iso8601(value.to_s)
  rescue Date::Error
    nil
  end

  def counsel_content
    super || build_counsel_content
  end

  # 목록에 보여줄 내용 앞부분
  def summary
    counsel_content.content.presence&.squish&.truncate(TITLE_LENGTH, omission: '…') || title
  end

  # 목록에 다 나오지 않아서 더보기가 필요한지
  def summarized?
    counsel_content.content.to_s.squish.length > TITLE_LENGTH
  end

  def person
    user || temp_user
  end

  def user_name
    @user_name || person&.name
  end

  def user_phone
    @user_phone || person&.phone
  end

  # 수정하면서 무엇이 바뀌었는지 이력을 남긴다.
  def update_with_log(attributes, editor:)
    before = log_values
    transaction do
      next false unless update(attributes)

      after = log_values
      changed = LOG_FIELDS.reject { |field| before[field] == after[field] }
      if changed.any? || change_content.present?
        log = counsel_edit_logs.create!(admin: editor, content: change_content, revision: counsel_edit_logs.maximum(:revision).to_i + 1)
        changed.each { |field| log.counsel_edit_log_fields.create!(field: field, origin: before[field], changed_value: after[field]) }
      end
      true
    end
  end

  private

  def log_values
    LOG_FIELDS.index_with { |field| (field == 'content' ? counsel_content.content : public_send(field)).to_s }
  end

  def person_required?
    user_id.nil? && (new_record? || user_id_changed? || !@user_name.nil?)
  end

  # 제목은 따로 입력받지 않고 내용 앞부분을 쓴다.
  def set_title
    self.title = summary if counsel_content.content.present?
  end

  def people_belong_to_branch
    errors.add(:user_id, :invalid) if user_id_changed? && user_id && user&.branch_id != branch_id
    errors.add(:admin_id, :invalid) if admin_id_changed? && admin_id && admin&.branch_id != branch_id
    errors.add(:manager_id, :invalid) if manager_id_changed? && manager_id && manager&.branch_id != branch_id
  end

  def sync_temp_user
    if user_id
      temp_user&.destroy!
      association(:temp_user).reset
    elsif @user_name
      (temp_user || build_temp_user).update!(branch_id: branch_id, name: @user_name.strip, phone: @user_phone.to_s.delete('-').strip)
    end
    @user_name = @user_phone = nil
  end
end
