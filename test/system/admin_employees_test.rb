require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminEmployeesSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'choose members over several pages and change their FC' do
    branch = create_branch('b1')
    fc = Admin.create!(branch: branch, name: '이FC', is_fc: true)
    other = Admin.create!(branch: branch, name: '최FC', is_fc: true)
    users = Array.new(23) { |i| User.create!(branch: branch, name: format('회원%02d', i), phone: "010111122#{format('%02d', i)}").tap { |u| UserFc.create!(user: u, admin: fc) } }
    user = create_admin(branch)
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_employee_path(fc)
    click_link '담당회원'
    assert_selector '#employee_people_table tbody tr', count: 10
    assert_button '변경', disabled: true
    assert_text '회원을 선택해주세요'

    # 행을 눌러 하나 고르고 다음 페이지로 가도 남아 있다.
    first('#employee_people_table tbody tr').find('td:first-child').click
    assert_text '선택된 1명을'
    within('#employee_people') { click_link '2' }
    assert_selector '#employee_people_table td', text: '회원12'
    assert_text '선택된 1명을'
    find('#employee_people_table thead input').click
    assert_text '선택된 11명을'
    shot 'employee_users'
    within('#employee_people') { click_link '1', exact: true }
    assert_selector '#employee_people_table td', text: '회원22'
    assert_selector '#employee_people_table tbody input:checked', count: 1

    check '전체선택'
    assert_text '선택된 23명을'
    first('#employee_people_table tbody input').click
    assert_text '선택된 22명을'
    select '홀수 페이지 선택', from: 'select_pages'
    assert_text '선택된 13명을'
    assert_unchecked_field '전체선택'
    select '짝수 페이지 선택', from: 'select_pages'
    assert_text '선택된 10명을'
    assert_no_selector '#employee_people_table tbody input:checked'
    first('#employee_people_table tbody input').click
    assert_text '선택된 11명을'

    select '최FC FC로 변경합니다', from: 'change_fc_id'
    click_button '변경'
    assert_text '회원의 담당자가 변경되었습니다'
    assert_text '총 12명의 담당회원이 있습니다'
    assert_equal [users[22], *users[3..12]].map(&:id).sort, UserFc.where(admin_id: other.id).pluck(:user_id).sort

    Counsel.create!(branch: branch, manager: fc, user: users[0], registered_date: Date.current, counsel_content_attributes: { content: '문의' })
    click_link '상담회원'
    assert_selector '#employee_people_table tbody tr', count: 1
    find('#employee_people_search button').click
    select '처리완료', from: 's_complete'
    within('.user_sub, .col-xl-8', match: :first) { click_button '검색' }
    assert_text '해당 데이터가 없습니다.'
    assert has_select?('s_complete', selected: '처리완료')
    select '처리중', from: 's_complete'
    within('.user_sub, .col-xl-8', match: :first) { click_button '검색' }
    assert_selector '#employee_people_table tbody input', count: 1
    shot 'employee_counsels'
    check '전체선택'
    click_button '변경'
    assert_text '총 0건의 상담이 있습니다'
    assert_nil Counsel.last.manager_id
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
