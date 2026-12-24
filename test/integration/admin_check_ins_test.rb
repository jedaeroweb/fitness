require 'test_helper'
require 'test_helpers/admin_setup'

class AdminCheckInsTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    @other_branch = create_branch('b2')
    create_sales_masters
    @kim = User.create!(branch: @branch, name: '김하나', phone: '01012345678')
    @lee = User.create!(branch: @branch, name: '이두리', phone: '01099991234')
    log_in create_admin(@branch)
    travel_to Time.zone.local(2026, 12, 23, 15, 0, 30)
  end

  test 'lists one day, latest first, and shows the latest or the chosen member' do
    early = check_in(@kim, '2026-12-23 00:00:00')
    late = check_in(@lee, '2026-12-23 08:05:00')
    check_in(@kim, '2026-12-22 23:59:59')
    check_in(User.create!(branch: @other_branch, name: '타지점'), '2026-12-23 09:00:00', @other_branch)
    get admin_check_ins_path
    assert_response :success
    assert_equal %w[이두리 김하나], names
    assert_select '#check_in_count', '2건'
    assert_select '#check_in_member_name', '이두리'
    assert_select ".list-group-item.active[href='#{admin_check_in_path(late)}']"
    assert_select '.translation_missing', 0

    assert_select '.gender-icon', 0
    @kim.update!(gender: true)
    get admin_check_in_path(early)
    assert_select '#check_in_member_name', '김하나'
    assert_select '#check_in_member svg.gender-icon.male', 1
    assert_select '#check_in_member dd', '2회'
    assert_select '#check_in_member dd', /12월 22일 \(화\) 23:59/

    { '2026-12-22' => ['김하나'], '2026-12-21' => [], '2027-01-01' => %w[이두리 김하나], 'x' => %w[이두리 김하나] }.each do |date, found|
      get admin_check_ins_path(date: date)
      assert_response :success
      assert_equal found, names, date
    end
    get admin_check_in_path(check_in(@lee, '2026-12-01 10:00:00'))
    assert_equal ['이두리'], names
    assert_select "#check_in_list_date[value='2026-12-01']"
    get admin_check_in_path(CheckIn.find_by!(branch: @other_branch))
    assert_response :not_found
  end

  test 'pages the day and keeps the page when another member is chosen' do
    12.times { |i| check_in(@kim, "2026-12-23 08:#{10 + i}:00") }
    get admin_check_ins_path(page: 2)
    assert_equal 2, names.size
    assert_select '#daily_check_ins a small', '2'
    get css_select('#daily_check_ins a').last['href']
    assert_equal 2, names.size
  end

  test 'finds members to register and warns about earlier entries and missing enrolls' do
    enroll(@kim, '2026-12-01', '2026-12-31')
    check_in(@kim, '2026-12-23 08:05:00')
    User.create!(branch: @other_branch, name: '김타점', phone: '01012340000')
    get admin_check_ins_path(search_word: '1234', date: '2026-12-23'), headers: { 'Turbo-Frame' => 'check_in_candidates' }
    assert_response :success
    assert_select 'turbo-frame#check_in_candidates li', 2
    assert_select '#daily_check_ins', 0
    assert_select 'li', text: /김하나.*08:05 출입함/m
    assert_select 'li', text: /김하나.*이용 중인 수강이 없습니다/m, count: 0
    assert_select 'li', text: /이두리.*이용 중인 수강이 없습니다/m
    assert_select "button[form=new_check_in][value='#{@kim.id}'][data-turbo-confirm]"
    assert_select "button[form=new_check_in][value='#{@lee.id}']:not([data-turbo-confirm])"

    9.times { |i| User.create!(branch: @branch, name: "박#{i}") }
    get admin_check_ins_path(search_word: '박')
    assert_select '#check_in_candidates li', 8
    assert_match '더 있습니다', response.body
    get admin_check_ins_path(search_word: '없음')
    assert_select '#check_in_candidates', /검색된 사람이 없습니다/
  end

  test 'registers now or at the given time and deletes, staying on the day' do
    post admin_check_ins_path, params: { from: 'daily', check_in: { user_id: @kim.id } }
    record = CheckIn.sole
    assert_redirected_to admin_check_in_path(record)
    assert_equal [Time.zone.local(2026, 12, 23, 15, 0, 30), @branch.id], record.values_at(:in_time, :branch_id)
    assert_no_difference('CheckIn.count') { post admin_check_ins_path, params: { from: 'daily', check_in: { user_id: @kim.id } } }
    assert_match '이미 등록되어 있습니다', flash[:alert]

    get admin_check_ins_path(date: '2026-12-20')
    assert_select "#new_check_in input[name='check_in[in_time]'][type=time][value='15:00']"
    post admin_check_ins_path, params: { from: 'daily', date: '2026-12-20', check_in: { user_id: @kim.id, in_time: '07:30' } }
    past = CheckIn.order(:id).last
    assert_equal Time.zone.local(2026, 12, 20, 7, 30), past.in_time
    delete admin_check_in_path(past), params: { from: 'daily' }
    assert_redirected_to admin_check_ins_path(date: '2026-12-20')
    assert_equal [record], CheckIn.all.to_a

    stranger = User.create!(branch: @other_branch, name: '타지점')
    post admin_check_ins_path, params: { from: 'daily', check_in: { user_id: stranger.id } }
    assert_response :not_found
    ['', '25:00', 'x'].each do |time|
      assert_no_difference('CheckIn.count') { post admin_check_ins_path, params: { from: 'daily', date: '2026-12-20', check_in: { user_id: @kim.id, in_time: time } } }
      assert_redirected_to admin_check_ins_path(date: '2026-12-20')
      assert_match '출입시간', flash[:alert]
    end
    get new_admin_check_in_path
    assert_redirected_to admin_check_ins_path
  end

  test 'shows running enrolls and lockers with the days left' do
    record = check_in(@kim, '2026-12-23 08:05:00')
    enroll(@kim, '2026-10-01', '2026-11-30')
    get admin_check_in_path(record)
    assert_select '#check_in_enrolls .alert', /이용 중인 수강이 없습니다.*2026.*11.*30.*종료/m
    enroll(@kim, '2026-12-01', '2026-12-26')
    enroll(@kim, '2027-01-01', '2027-01-31')
    locker = create_locker(@branch)
    assert LockerRental.new(user_id: @kim.id, locker: locker, no: 3, quantity: 1, start_date: '2026-11-20', end_date: '2026-12-20', price: 0, transaction_date: '2026-11-20').save_sale(@branch.id)
    get admin_check_in_path(record)
    assert_select '#check_in_enrolls .alert', 0
    assert_select '#check_in_enrolls tbody tr', 2
    assert_select '#check_in_enrolls .text-bg-warning', '3일 남음'
    assert_select '#check_in_rentals li', /3번.*3일 지남/m
  end

  test 'survives a deleted member and hides the buttons from readers' do
    record = check_in(@lee, '2026-12-23 08:05:00')
    @lee.delete
    get admin_check_ins_path
    assert_response :success
    assert_select '#check_in_member'
    delete destroy_user_session_path
    log_in create_admin(@branch, email: 'reader@example.com', role: 'reader')
    get admin_check_ins_path(search_word: '김')
    assert_response :success
    assert_select '#check_in_register, #check_in_member form', 0
    post admin_check_ins_path, params: { from: 'daily', check_in: { user_id: @kim.id } }
    assert_response :forbidden
    delete admin_check_in_path(record)
    assert_response :forbidden
  end

  private

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end

  def names
    css_select('#daily_check_ins a .flex-grow-1').map { |name| name.text.strip }
  end

  def check_in(user, time, branch = @branch)
    CheckIn.create!(branch: branch, user: user, in_time: Time.zone.parse(time))
  end

  def enroll(user, from, to)
    @course ||= Course.create!(product: Product.create!(branch: @branch, title: '헬스', price: 10_000))
    record = Enroll.new(user_id: user.id, course_id: @course.id, quantity: 1, start_date: from, end_date: to, price: 0, transaction_date: from)
    assert record.save_sale(@branch.id), record.errors.full_messages.inspect
  end
end
