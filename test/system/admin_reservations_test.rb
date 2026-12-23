require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminReservationsSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'book from an empty slot, complete it and see it in every calendar' do
    branch = create_branch('b1')
    create_sales_masters
    { 1 => 'month', 2 => 'week', 3 => 'day', 4 => 'count' }.each { |id, title| PeriodType.find_or_create_by!(id: id) { |t| t.title = title } }
    trainer = Admin.create!(branch: branch, name: '박강사', is_trainer: true, commission_rate: 40)
    member = User.create!(branch: branch, name: '김회원', phone: '01011112222')
    User.create!(branch: branch, name: '이회원', phone: '01011113333')
    pt = Course.create!(product: Product.create!(branch: branch, title: 'PT 10회', price: 500_000), lesson_period: 10, period_type_id: 4)
    user = create_admin(branch)
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('#sl_login_form [type=submit]').click
    assert_no_current_path new_user_session_path

    # 횟수 과목을 고르면 단위, 종료일, 가격이 맞춰진다.
    visit new_admin_enroll_path(user_id: member.id)
    select 'PT 10회 (10회)', from: 'enroll_course_id'
    select '박강사', from: 'enroll_trainer_id'
    assert_field 'enroll_quantity', with: '10'
    assert_field 'enroll_end_date', with: (Date.current.months_since(6) - 1).iso8601
    assert_field 'enroll_price', with: '500000'
    click_button '수강신청'
    assert_text '남은 횟수 10회'

    visit admin_reservations_path
    find("a.slot-add[href*='time=18%3A00']").click
    assert_selector '#reservation_form input[type=submit][disabled]'
    click_link '이회원'
    assert_text '횟수가 남은 PT 수강이 없습니다.'
    select '상담', from: 'reservation_reservation_type'
    assert_no_text '횟수가 남은 PT 수강이 없습니다.'
    select 'PT', from: 'reservation_reservation_type'
    click_link '회원 다시 선택'
    click_link '김회원'
    assert_selector '#reservation_enroll_id option', text: '남은 횟수 10회'
    assert_select 'reservation_manager_id', selected: '박강사'
    shot 'form'
    click_button '등록'
    assert_selector '.slot.waiting', text: '김회원'

    accept_confirm { click_button '완료처리' }
    assert_selector '.slot.complete', text: '김회원'
    assert_equal ['complete', 20_000, trainer.id], Reservation.last.values_at(:status, :commission, :manager_id)
    find('.slot').click
    assert_text '9 / 10회'
    shot 'show'

    trainers = [trainer, Admin.create!(branch: branch, name: '최강사', is_trainer: true)]
    [[0, 10], [0, 10], [0, 11], [1, 9], [2, 14], [-1, 20], [6, 10]].each_with_index do |(days, hour), index|
      Reservation.create!(branch: branch, user: member, manager: trainers[index % 2], reservation_type: 'OT', date: Date.current + days, time: format('%02d:00', hour), status: index == 2 ? 'no_show' : 'waiting')
    end
    execute_script("localStorage.setItem('theme', 'light')")
    %w[day week month].each do |view|
      visit admin_reservations_path(view: view)
      assert_selector ".reservation-table.#{view}"
      assert evaluate_script("(t => t.scrollWidth <= t.clientWidth)(document.querySelector('.table-responsive'))"), view
      shot view
    end
    # 날짜를 고르면 보던 달력에서 그 날짜로 옮긴다.
    execute_script("const d = document.getElementById('reservation_list_date'); d.value = '2026-01-15'; d.dispatchEvent(new Event('change', { bubbles: true }))")
    assert_current_path(/view=month.*date=2026-01-15/)
    select '최강사', from: 'trainer'
    assert_current_path(/view=month.*date=2026-01-15.*trainer=#{trainers.last.id}/)
    assert_selector '.month-day', minimum: 31
    visit admin_home_reservations_path(member)
    shot 'member'
    execute_script("localStorage.setItem('theme', 'dark')")
    current_window.resize_to(420, 900)
    %w[day week].each do |view|
      visit admin_reservations_path(view: view)
      assert_selector ".reservation-table.#{view}"
      assert evaluate_script('document.documentElement.scrollWidth <= document.documentElement.clientWidth'), view
      shot "mobile_#{view}"
    end
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/rsv_#{name}.png") if ENV['SHOT_DIR']
  end
end
