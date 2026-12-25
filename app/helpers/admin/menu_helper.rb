module Admin::MenuHelper
  # 브라우저 탭 제목. 지점이 둘 이상이면 어느 지점인지도 보여준다.
  def admin_page_title
    company = @current_branch&.company
    return t(:service_name) if company.nil?

    company.branches.where(enable: true).many? ? "#{company.title}-#{@current_branch.title}" : company.title
  end

  # 왼쪽 메뉴: 이름, 아이콘, 경로, 이 메뉴에 속하는 컨트롤러. 볼 수 있는 첫 화면으로 가고, 볼 수 있는 화면이 없으면 나오지 않는다.
  def main_menu_items
    model = ->(name) { t(name, scope: 'activerecord.models') }
    [
      [model[:user], 'people', { User => admin_users_path, Group => admin_groups_path, CheckIn => admin_check_ins_path }, %w[home users groups check_ins searches]],
      [model[:locker_rental], 'lock', { LockerRental => admin_locker_rentals_path }, %w[locker_rentals]],
      [model[:order], 'receipt_long', { Enroll => admin_enrolls_path, SportsWearRental => admin_sports_wear_rentals_path }, %w[enrolls orders sports_wear_rentals]],
      [model[:reservation], 'event', { Reservation => admin_reservations_path }, %w[reservations]],
      [model[:product], 'inventory_2', { Course => admin_courses_path, Locker => admin_lockers_path, SportsWear => admin_sports_wears_path, Product => admin_products_path }, %w[courses lockers sports_wears products]],
      [t('sales_report.menu'), 'attach_money', { Account => admin_accounts_path }, %w[accounts account_employees order_days search_ys analysis]],
      [model[:message], 'chat', { Message => admin_messages_path }, %w[messages prepared_messages]],
      [model[:counsel], 'support_agent', { Counsel => admin_counsels_path }, %w[counsels]],
      [model[:employee], 'badge', { Admin => admin_employees_path }, %w[admins employees contacts faqs]]
    ].filter_map do |name, icon, paths, controllers|
      path = paths.find { |subject, _| can?(:read, subject) }&.last
      [name, icon, path, controllers] if path
    end
  end

  # 관리자메뉴와 설정에서 지금 화면. 위의 주메뉴에 있는 화면(상품)은 거기에만 표시한다.
  def admin_menu_current?(name)
    controller_name == name.to_s && main_menu_items.none? { |_, _, _, controllers| controllers.include?(controller_name) }
  end

  # 위쪽 탭이 없는 화면에 보여줄 지금 화면의 메뉴 이름
  def current_menu_title
    return t("admin_menu.#{controller_name}") if (admin_menu_items + setting_menu_items).any? { |name, _| name.to_s == controller_name }

    main_menu_items.find { |_, _, _, controllers| controllers.include?(controller_name) }&.first
  end

  # 위쪽 탭 하나
  def section_tab(text, path, *controllers)
    active = controllers.include?(controller_name)
    tag.li { link_to text, path, class: ['section-tab', { active: active }], 'aria-current': ('page' if active) }
  end

  # 왼쪽 "관리자메뉴"에 나오는 항목: [라우터 이름, 아이콘, 볼 수 있는지]
  def admin_menu_items
    staff = !current_admin.role?(:reader)

    [
      [:notices, 'view_headline', can?(:read, Notice)],
      [:error_reports, 'view_headline', true],
      [:counsel_requests, 'call_split', true],
      [:user_stop_requests, 'call_split', true],
      [:roles, 'badge', can?(:manage, Role)],
      [:permissions, 'admin_panel_settings', can?(:manage, Permission)],
      [:order_block_excels, 'fitness_center', staff],
      [:enroll_pts, 'fitness_center', staff],
      [:no_fcs, 'fitness_center', can?(:read, Admin) && can?(:read, User)],
      [:order_edit_logs, 'device_hub', staff],
      [:account_edit_logs, 'device_hub', staff],
      [:counsel_edit_logs, 'device_hub', can?(:read, CounselEditLog)]
    ].filter_map { |name, icon, visible| [name, icon] if visible }
  end

  # 왼쪽 "설정"에 나오는 항목. 최고관리자와 센터관리자에게만 보인다.
  def setting_menu_items
    return [] unless current_admin.settings_manager?

    [([:company, 'business'] if can?(:manage, Company)), *Admin::SettingsHelper::SETTING_ICONS.select { |name, _| can?(:read, name.to_s.classify.constantize) }].compact
  end
end
