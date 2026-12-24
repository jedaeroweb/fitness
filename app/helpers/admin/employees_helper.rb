module Admin::EmployeesHelper
  FC_TABS = %w[users counsels].freeze
  EMPLOYEE_STATUS_COLORS = { 'H' => 'success', 'R' => 'secondary', 'L' => 'warning' }.freeze

  # 삭제하기 전에 묻는 말. 삭제하면 담당회원을 한꺼번에 옮길 수 없으므로 남은 담당회원을 같이 알린다.
  def delete_employee_confirm(admin)
    charges = User.where(enable: true).where(id: UserFc.where(admin_id: admin.id).select(:user_id))
                  .or(User.where(enable: true).where(id: UserTrainer.where(admin_id: admin.id).select(:user_id))).count
    [t('employees.delete_confirm', name: admin.name), (t('employees.delete_charges', count: charges) if charges.positive?)].compact.join("\n\n")
  end

  def employee_status_options
    Admin::STATUSES.map { |status| [t("employees.work_statuses.#{status}"), status] }
  end

  def employee_status_badge(admin)
    tag.span t("employees.work_statuses.#{admin.status}"), class: "badge text-bg-#{EMPLOYEE_STATUS_COLORS.fetch(admin.status)}"
  end

  # 왼쪽 직원 목록에서 다른 직원을 눌러도 보고 있던 탭을 유지한다.
  def employee_tab_path(admin)
    return admin_employee_path(admin, list_params) unless controller_name == 'employees' && FC_TABS.include?(action_name)

    url_for({ action: action_name, id: admin.id, only_path: true }.merge(list_params))
  end

  def fc_period_options
    FcMembers::PERIODS.keys.map { |period| [period == '-' ? '-' : t("employees.periods.m#{period}"), period] }
  end

  # 담당회원, FC 미지정 회원의 검색 항목
  def fc_member_search_fields
    statuses = FcMembers::STATUSES.map { |status| [t("employees.statuses.#{status}"), status] }
    [[:status, t('employees.columns.status'), statuses], [:period, t('employees.columns.period'), fc_period_options]]
  end

  def employee_person_label(person)
    "#{person.name} / #{add_hyphen(person.phone.presence) || t(:not_inserted)}"
  end
end
