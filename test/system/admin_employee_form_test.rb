require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminEmployeeFormSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'add an employee and edit it' do
    branch = create_branch('b1')
    Role.create!(role: 'sub_operator', title: '직원')
    user = create_admin(branch)
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_employees_path
    click_link '직원 추가'
    fill_in 'admin_name', with: '김신입'
    choose '여'
    assert_no_field 'admin_commission_rate'
    check '트레이너'
    fill_in 'admin_commission_rate', with: 40
    fill_in 'admin_email', with: 'new@example.com'
    find('#admin_memo button').click
    fill_in 'admin_admin_contents_attributes_0_content', with: '오전 근무'
    shot 'employee_form'
    click_button '등록'
    assert_selector '#error_explanation', text: '비밀번호'
    assert_field 'admin_admin_contents_attributes_0_content', with: '오전 근무'
    assert has_select?('admin_role_id', selected: '직원')
    fill_in 'admin_password', with: 'secret1'
    click_button '등록'
    assert_selector '.alert-success', text: '성공적으로 등록되었습니다.', count: 1
    assert_text 'new@example.com'
    assert_text '40%'
    shot 'employee_show'

    find("a[title='수정']").click
    check 'FC'
    click_button '수정'
    assert_text '성공적으로 수정되었습니다.'
    assert_link '담당회원'
    assert Admin.last.user.authenticate('secret1')
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
