require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminHomeCheckInsSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'picking a day on the calendar sets the date to register' do
    branch = create_branch('b1')
    member = User.create!(branch: branch, name: '김회원', phone: '01011112222')
    today = Date.current
    last_month = today.prev_month.beginning_of_month
    [last_month + 4, last_month + 9].each { |day| CheckIn.create!(branch: branch, user: member, in_time: day.in_time_zone + 8.hours) }
    user = create_admin(branch)
    user.update!(phone: '01033334444')
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_home_check_ins_path(member)
    if today != today.end_of_month
      future = find("[data-date='#{today + 1}'][disabled]")
      cell = future.find(:xpath, '..')
      assert_equal 'not-allowed', cell.style('cursor')['cursor']
      assert_equal 'rgba(0, 0, 0, 0)', future.style('border-top-color')['border-top-color']
      cell.hover
      shot 'check_ins_future'
      before = in_time
      cell.click
      assert_equal before, in_time
    end
    within('#check_in_calendar') do
      assert_text "#{today.year}년 #{today.month}월"
      assert_selector "[data-date='#{today}'][aria-pressed=true]"
      assert_selector '[data-check-in-calendar-target=next][disabled]'
      find("[aria-label='이전 달']").click
      assert_text "#{last_month.year}년 #{last_month.month}월"
      assert_selector '[data-attended]', count: 2
    end
    assert_selector '#check_in_list tbody tr', count: 2
    time = in_time[11..]
    day = last_month + 14
    assert_equal 0, highlights
    find("[data-date='#{day}']").click
    assert_equal 1, highlights
    shot 'check_ins_fade'
    sleep 2
    assert_equal 0, highlights
    assert_equal "#{day}T#{time}", in_time
    assert_selector "[data-date='#{day}'][aria-pressed=true]"
    shot 'check_ins'
    click_button '등록'
    # 등록한 달의 달력과 목록이 그대로 보인다.
    assert_selector '#check_in_list tbody tr', count: 3
    assert_text day.strftime('%Y년 %-m월 %-d일')
    assert_selector '[data-attended]', count: 3
    click_button '오늘'
    assert_equal today.to_s, in_time[0, 10]
    assert_text '이 달에는 입출입 기록이 없습니다.'
    find("[aria-label='이전 달']").click
    assert_selector '#check_in_list tbody tr', count: 3
    accept_confirm { first('#check_in_list a', text: '삭제').click }
    assert_text '성공적으로 삭제'
    assert_selector '#check_in_list tbody tr', count: 2
  end

  private

  def in_time
    evaluate_script("document.querySelector('#new_check_in [type=datetime-local]').value")
  end

  def highlights
    evaluate_script("document.querySelector('#new_check_in [type=datetime-local]').getAnimations().filter(a => !(a instanceof CSSTransition)).length")
  end

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
