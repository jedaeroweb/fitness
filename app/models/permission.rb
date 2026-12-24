# 역할(Role)이나 직원(Admin)의 권한 중에서 기본값과 다르게 정한 것 하나.
# 역할은 등급의 기본값에서, 직원은 자기 역할의 권한에서 달라진 것만 적는다.
class Permission < ApplicationRecord
  ACTIONS = %w[read create update destroy].freeze

  # 묶음 => { 기능 => 고를 수 있는 권한 }
  GROUPS = {
    members: { user: ACTIONS, group: ACTIONS, check_in: %w[read create destroy], body: ACTIONS, memo: ACTIONS },
    sales: { enroll: %w[read create update], locker_rental: %w[read create update], sports_wear_rental: ACTIONS, order: ACTIONS, account: ACTIONS },
    products: { course: ACTIONS, locker: ACTIONS, sports_wear: ACTIONS, product: ACTIONS },
    operation: { reservation: ACTIONS, counsel: ACTIONS, counsel_edit_log: %w[read destroy], message: ACTIONS, notice: ACTIONS, employee: ACTIONS }
  }.freeze
  FEATURES = GROUPS.values.reduce(:merge).transform_keys(&:to_s).freeze

  belongs_to :company
  belongs_to :subject, polymorphic: true

  validates :feature, inclusion: { in: FEATURES.keys }
  validates :action, inclusion: { in: ACTIONS }

  class << self
    # { 'user' => { 'read' => true, ... }, ... }
    def of(subject, company_id)
      case subject
      when Role then changed(defaults(subject), subject, company_id)
      when Admin then subject.role ? changed(of(subject.role, company_id), subject, company_id) : build { false }
      end
    end

    # 바꾸기 전의 권한. 역할은 등급의 기본값, 직원은 역할의 권한
    def base_of(subject, company_id)
      subject.is_a?(Role) ? defaults(subject) : of(subject.role, company_id)
    end

    # checked: { 'user' => ['read', 'create'] }. 조회할 수 없으면 나머지도 할 수 없다.
    def replace(subject, company_id, checked)
      base = base_of(subject, company_id)
      rows = FEATURES.flat_map do |feature, actions|
        picked = Array(checked[feature])
        picked = [] unless picked.include?('read')
        actions.filter_map { |action| { feature: feature, action: action, allowed: picked.include?(action) } if base[feature][action] != picked.include?(action) }
      end
      transaction do
        where(company_id: company_id, subject: subject).delete_all
        rows.each { |row| create!(company_id: company_id, subject: subject, **row) }
      end
    end

    # 등급의 기본값
    def defaults(role)
      build do |feature, action|
        case role.role
        when 'super_administrator', 'administrator' then true
        when 'sub_administrator' then [feature, action] != %w[counsel_edit_log destroy]
        when 'operator' then feature == 'group' ? action.in?(%w[read update]) : [feature, action] != %w[counsel_edit_log destroy]
        when 'sub_operator' then sub_operator?(feature, action)
        when 'reader' then action == 'read' && !feature.in?(%w[group employee counsel_edit_log])
        else false
        end
      end
    end

    private

    def sub_operator?(feature, action)
      case feature
      when 'group', 'product' then false
      when 'employee' then action == 'read'
      when 'order', 'account' then action.in?(%w[read create])
      when 'counsel_edit_log' then action != 'destroy'
      else true
      end
    end

    def build
      FEATURES.to_h { |feature, actions| [feature, actions.index_with { |action| yield(feature, action) }] }
    end

    # 최고관리자는 바꿀 수 없다.
    def changed(matrix, subject, company_id)
      return matrix if (subject.is_a?(Role) ? subject : subject.role).role == 'super_administrator'

      where(company_id: company_id, subject: subject).each do |row|
        matrix[row.feature][row.action] = row.allowed if matrix.dig(row.feature, row.action) != nil
      end
      matrix.each_value { |actions| actions.transform_values! { false } unless actions['read'] }
    end
  end
end
