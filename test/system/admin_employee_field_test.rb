require 'application_system_test_case'
require 'test_helpers/admin_setup'

# 직원 정보 카드의 항목을 눌러서 고치기
class AdminEmployeeFieldSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'items are changed by clicking them' do
    branch = create_branch('b1')
    Role.find_or_create_by!(role: 'reader') { |r| r.title = '알바생' }
    me = create_admin(branch)
    staff = create_admin(branch, email: 's@example.com', role: 'operator').admin
    visit '/users/login'
    fill_in 'sl_email', with: me.email
    fill_in 'sl_password', with: PASSWORD
    find('#sl_login_form button[type=submit]').click
    assert_selector '.admin-layout'
    visit "/admin/employees/#{staff.id}"
    find('#field_name_button').click
    find('#field_name_input').set("홍길동\n")
    assert_selector '#field_name .inline-saved'
    assert_selector '#person_profile', text: '홍길동'
    assert_selector '#employee-list', text: '홍길동'
    find('#field_duties_button').click
    find('#field_duties .dropdown-item', text: 'FC, 트레이너').click
    assert_selector '#field_commission_rate'
    assert_selector '#employee_tabs li', count: 3
    find('#field_commission_rate_button').click
    find('#field_commission_rate_input').set("25\n")
    assert_selector '#field_commission_rate', text: '25%'
    find('#field_phone_button').click
    find('#field_phone_input').send_keys('123', :escape)
    assert_no_selector '#field_phone_input'
  end
end
