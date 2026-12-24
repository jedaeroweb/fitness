require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminPermissionsSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'permissions of a new role are set in the table' do
    titles = %w[최고관리자 센터관리자 지점관리자 팀장 직원 알바생]
    Role::RANKS.zip(titles) { |role, title| (Role.default(role) || Role.new(role: role)).update!(title: title) }
    branch = create_branch('b1')
    boss = create_admin(branch)
    create_admin(branch, email: 'staff@example.com', role: 'sub_operator').admin.update!(name: '박직원')
    visit new_user_session_path
    fill_in 'user[email]', with: boss.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_selector '#main-menu'

    visit admin_roles_path
    shot 'roles'
    click_link '역할 추가'
    fill_in 'role_title', with: '인포데스크'
    select '직원', from: 'role_role'
    click_button '추가하고 권한 정하기'
    assert_selector '.catalog-categories a.active', text: '인포데스크'
    find('#permission_account_read').click
    assert_no_checked_field 'permission_account_create'
    find('#permission_product_create').click
    assert_checked_field 'permission_product_read'
    assert_selector '.permission-cell.changed', count: 4
    shot 'permissions'
    within('#permission-form') { click_button '저장' }
    assert_selector '.message-notice, #messages, .alert-success'
    assert_selector '.permission-cell.changed', count: 4
    assert_no_checked_field 'permission_account_read'

    click_link '직원별'
    assert_select 'employee_id', selected: '박직원 (직원)'
    current_window.resize_to(420, 900)
    assert evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')
    shot 'permissions_mobile'
    current_window.resize_to(1400, 1400)
    visit admin_permissions_path(role_id: Role.find_by(title: '인포데스크'))
    accept_confirm { click_link '기본값으로 되돌리기' }
    assert_no_selector '.permission-cell.changed'
  end

  private

  def shot(name) = (page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR'])
end
