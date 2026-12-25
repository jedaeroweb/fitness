require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminEnrollsSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'search a member, pick a course and enroll' do
    branch = create_branch('b1')
    create_sales_masters
    { 1 => 'month', 2 => 'week', 3 => 'day' }.each { |id, title| PeriodType.find_or_create_by!(id: id) { |t| t.title = title } }
    Course.create!(product: Product.create!(branch: branch, title: '헬스', price: 20_000))
    Course.create!(product: Product.create!(branch: branch, title: '요가', price: 60_000), lesson_period: 2)
    Course.create!(product: Product.create!(branch: branch, title: '필라테스', price: 60_000), lesson_period: 2, period_type_id: 2)
    Admin.create!(branch: branch, name: '박강사', is_trainer: true)
    User.create!(branch: branch, name: '김회원', phone: '01011112222')
    user = create_admin(branch)
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit new_admin_enroll_path(course_id: Course.first.id, trainer_id: Admin.find_by!(name: '박강사').id)
    assert_equal ['헬스 (1개월)', '박강사'], all('article:not(#order_account) .picked-text').map(&:text)
    shot 'enroll_picked'
    click_button '과목 다시 선택'
    assert has_select?('enroll_course_id', selected: '헬스 (1개월)')
    select '요가 (2개월)', from: 'enroll_course_id'
    assert_field 'enroll_price', with: '60000'
    click_button '담당강사 다시 선택'
    assert has_select?('enroll_trainer_id', selected: '박강사')

    visit new_admin_enroll_path
    select '요가 (2개월)', from: 'enroll_course_id'
    assert_field 'enroll_quantity', with: '2'
    assert_field 'enroll_price', with: '60000'
    assert_field 'enroll_end_date', with: (Date.current.months_since(2) - 1).iso8601
    fill_in 'enroll_quantity', with: 4
    find('#dc_rate').click
    assert_field 'enroll_price', with: '120000'
    assert_field 'enroll_end_date', with: (Date.current.months_since(4) - 1).iso8601
    select '필라테스 (2주)', from: 'enroll_course_id'
    assert_selector '[data-sale-form-target=unit]', text: '주'
    assert_field 'enroll_end_date', with: (Date.current + 13).iso8601
    fill_in 'dc_price', with: 10_000
    assert_field 'enroll_price', with: '50000'
    select '박강사', from: 'enroll_trainer_id'

    assert_selector '.form-submit [type=submit][disabled]'
    fill_in 'search_word', with: '김회'
    click_button '검색'
    assert_selector '#user_select_list a', count: 1
    find('#user_select_list a').click
    assert_selector '#user_info #user_name', text: '김회원'
    assert_field 'enroll_price', with: '50000'
    assert_no_field 'enroll_transaction_date'
    shot 'enroll_form'
    click_button '거래일 다시 선택'
    assert_field 'enroll_transaction_date', with: Date.current.iso8601
    execute_script("document.getElementById('enroll_transaction_date').value = '#{Date.current - 1}'")
    click_button '수강신청'
    assert_current_path admin_enrolls_path
    assert_selector '#enroll_list tbody tr', count: 1, text: '필라테스'
    assert_selector '#enroll_list td', text: '2주'
    assert_text '50,000'
    shot 'enroll_list'
    click_link '타일형'
    assert_selector '.tile-card', count: 1, text: '필라테스'
    shot 'enroll_tiles'
    find('.tile-card').click_link '종료'
    assert_selector '#myModal.show'
    assert_equal Date.current - 1, Account.last.transaction_date
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
