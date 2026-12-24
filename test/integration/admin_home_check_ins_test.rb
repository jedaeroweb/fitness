require 'test_helper'
require 'test_helpers/admin_setup'

class AdminHomeCheckInsTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    @member = User.create!(branch: @branch, name: '김회원', phone: '01011112222')
    @other = User.create!(branch: @branch, name: '박회원', phone: '01033334444')
    log_in create_admin(@branch)
    travel_to Time.zone.local(2026, 12, 22, 15, 0, 0)
  end

  test 'lists the check ins of the member and marks local dates on the calendar' do
    get admin_home_check_ins_path(@member)
    assert_select '#check_in_list', 0
    assert_select "#new_check_in input[name='check_in[in_time]'][value='2026-12-22T15:00:00']"

    check_in(@member, '2026-12-20 00:30:00')
    check_in(@member, '2026-12-21 08:05:00')
    check_in(@other, '2026-12-19 08:00:00')
    get admin_home_check_ins_path(@member)
    assert_select '#check_in_list tbody tr', 2
    assert_select '#check_in_list tbody tr:first-child td', text: '2026년 12월 21일 (월) 08:05'
    assert_select '#user_check_ins .summary, #check_in_list .btn-secondary', 0
    dates = css_select('[data-controller=check-in-calendar]').first['data-check-in-calendar-dates-value']
    assert_equal %w[2026-12-20 2026-12-21], JSON.parse(dates).sort
    assert_select '.translation_missing', 0
  end

  test 'registers and deletes' do
    post_check_in('2026-12-10T07:30:00')
    assert_redirected_to admin_home_check_ins_path(@member, month: '2026-12')
    record = CheckIn.sole
    assert_equal [Time.zone.local(2026, 12, 10, 7, 30), @branch.id, @member.id], record.values_at(:in_time, :branch_id, :user_id)

    delete admin_check_in_path(record)
    assert_redirected_to admin_home_check_ins_path(@member, month: '2026-12')
    assert_equal 0, CheckIn.count
  end

  test 'refuses blank, duplicate and future times' do
    post_check_in('2026-12-10T07:30:00')
    ['', '2026-12-10T07:30:00', '2026-12-23T00:00:00'].each do |time|
      assert_no_difference('CheckIn.count') { post_check_in(time) }
      assert_match admin_home_check_ins_path(@member), response.location
      assert_match '출입시간', flash[:alert]
      assert_no_match(/missing/i, flash[:alert])
    end
    assert_difference('CheckIn.count') { post_check_in('2026-12-22T23:00:00') }
  end

  test 'lists only the month on the calendar' do
    check_in(@member, '2026-11-30 23:59:59')
    check_in(@member, '2026-12-01 00:00:00')
    { nil => '12월 01일', '2026-11' => '11월 30일', '2027-05' => '12월 01일', 'x' => '12월 01일' }.each do |month, day|
      get admin_home_check_ins_path(@member, month: month)
      assert_select '#check_in_list tbody tr', { count: 1, text: /#{day}/ }, month
    end
    get admin_home_check_ins_path(@member, month: '2026-10')
    assert_select '#check_in_list', 0
    assert_select '#user_check_ins h3', text: '2026년 10월 입출입 목록'

    get admin_home_check_ins_path(@member, month: '2026-11'), headers: { 'Turbo-Frame' => 'user_check_ins' }
    assert_select 'turbo-frame#user_check_ins #check_in_list tbody tr', 1
    assert_select '#user-list', 0
  end

  test 'pages separately from the member list' do
    12.times { |i| check_in(@member, "2026-12-#{i + 1} 08:00:00") }
    get admin_home_check_ins_path(@member, check_in_page: 2)
    assert_select '#check_in_list tbody tr', 2
    assert_select '#user-list tbody tr', 2
  end

  test 'other branches are refused' do
    branch = create_branch('b2')
    foreign = User.create!(branch: branch, name: 'x')
    record = CheckIn.create!(branch: branch, user: foreign, in_time: '2026-12-01 08:00:00')
    post admin_check_ins_path, params: { check_in: { user_id: foreign.id, in_time: '2026-12-10T07:30:00' } }
    assert_response :not_found
    delete admin_check_in_path(record)
    assert_response :not_found
    assert_equal 1, CheckIn.count
  end

  private

  def check_in(user, time)
    CheckIn.create!(branch: @branch, user: user, in_time: time)
  end

  def post_check_in(time)
    post admin_check_ins_path, params: { check_in: { user_id: @member.id, in_time: time } }
  end

  def log_in(user)
    delete destroy_user_session_path
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end
end
