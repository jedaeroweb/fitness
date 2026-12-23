require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminCheckInsSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'registers a member at the desk and moves between days' do
    branch = create_branch('b1')
    user = create_admin(branch)
    kim = User.create!(branch: branch, name: '김하나', phone: '01012345678', gender: false, birthday: '1995-03-02')
    lee = User.create!(branch: branch, name: '이두리', phone: '01099991234')
    yesterday = Date.current - 1
    CheckIn.create!(branch: branch, user: lee, in_time: yesterday.in_time_zone.change(hour: 9, min: 10))
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_check_ins_path
    assert_text '출입한 회원이 없습니다'
    fill_in 'search_word', with: "1234\n"
    assert_selector '#check_in_candidates li', count: 2
    assert_equal 0, evaluate_script("[...document.querySelectorAll('#check_in_candidates li *')].filter(e => e.scrollWidth > e.clientWidth + 1 && getComputedStyle(e).overflow === 'hidden').length")
    shot 'ci_candidates'
    find('#check_in_candidates li', text: '김하나').click_button('등록')
    assert_text '김하나 회원의 출입을 등록했습니다'
    assert_selector '#check_in_member_name', text: '김하나'
    assert_selector '#check_in_count', text: '1건'
    assert_equal [kim.id], CheckIn.where(in_time: Date.current.all_day).pluck(:user_id)
    assert_in_delta Time.current, CheckIn.last.in_time, 30
    assert_equal true, evaluate_script("document.querySelector('#check_in_date').scrollWidth <= document.querySelector('#check_in_date').clientWidth")
    shot 'ci_registered'

    # 같은 날 또 등록할 때는 물어본다.
    fill_in 'search_word', with: "김하나\n"
    dismiss_confirm(/이미 출입했습니다/) { find('#check_in_candidates li', text: '김하나').click_button('등록') }
    assert_equal 2, CheckIn.count

    find('[aria-label="이전 날"]').click
    assert_selector '#check_in_member_name', text: '이두리'
    assert_field 'check_in[in_time]', type: 'time'
    shot 'ci_past'
    fill_in 'search_word', with: "김하나\n"
    find('#check_in_candidates li', text: '김하나').click_button('등록')
    assert_selector '#check_in_count', text: '2건'
    assert_equal yesterday, CheckIn.last.in_time.to_date
    click_link '이두리'
    assert_selector '#check_in_member_name', text: '이두리'
    accept_confirm { click_button '출입 삭제' }
    assert_selector '#check_in_count', text: '1건'

    execute_script("const d = document.querySelector('#check_in_list_date'); d.value = '#{Date.current.iso8601}'; d.dispatchEvent(new Event('change', { bubbles: true }))")
    assert_current_path admin_check_ins_path(date: Date.current)
    assert_selector 'button[aria-label="다음 날"][disabled]'
    current_window.resize_to(420, 1200)
    assert_equal true, evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')
    shot 'ci_mobile'
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
