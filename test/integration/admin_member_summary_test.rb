require 'test_helper'
require 'test_helpers/admin_setup'

class AdminMemberSummaryTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    create_sales_masters
    { 1 => 'month', 4 => 'count' }.each { |id, title| PeriodType.find_or_create_by!(id: id) { |t| t.title = title } }
    @trainer = Admin.create!(branch: @branch, name: '박강사', is_trainer: true, commission_rate: 10)
    @member = User.create!(branch: @branch, name: '김회원', phone: '01011112222')
    @other = User.create!(branch: @branch, name: '다른회원', phone: '01011113333')
    log_in create_admin(@branch)
  end

  test 'a member without anything gets the empty texts and no PT table' do
    [admin_user_path(@member), admin_root_path].each do |path|
      get path
      assert_response :success
      assert_select '#user_enrolls_card td', '진행 중인 수강이 없습니다.'
      assert_select '#user_pts_card', 0
      assert_select '#user_accounts_card td', '결제 내역이 없습니다.'
      { locker: '대여 중인 락커가 없습니다.', check_in: '입출입 기록이 없습니다.', wear: '대여 중인 운동복이 없습니다.' }.each { |card, text| assert_select "#user_#{card}_card p", text }
      assert_select '.translation_missing', 0
    end
  end

  test 'enrolls, PT, payments and the current rentals of this member are shown' do
    health = ProductCategory.create!(branch: @branch, title: '헬스')
    sell(course('정기권', 1, category: health), price: 30_000, payment_method: 'mix', mix_cash: 10_000, mix_card: 20_000)
    sell(course('지난과목', 1), start_date: Date.current - 60, end_date: Date.current - 30)
    pt = sell(course('개인', 4), quantity: 10, price: 500_000, trainer_id: @trainer.id)
    Reservation.create!(branch: @branch, user: @member, manager: @trainer, enroll: pt, reservation_type: 'PT', status: 'waiting', progress_time: 50, date: Date.current + 1, time: '10:00')
    sell(course('남의과목', 1), member: @other)
    locker = create_locker(@branch)
    rent = ->(no, from, to) { LockerRental.new(user_id: @member.id, locker: locker, no: no, quantity: 1, start_date: from, end_date: to, price: 10_000, payment_method: 'card', transaction_date: Date.current).tap { |r| assert r.save_sale(@branch.id), r.errors.full_messages.inspect } }
    rent.(1, Date.current - 40, Date.current - 10)
    rent.(3, Date.current + 40, Date.current + 60)
    now = rent.(2, Date.current, Date.current + 29)
    CheckIn.create!(branch: @branch, user: @member, in_time: Time.zone.now.beginning_of_day - 1.hour)
    CheckIn.create!(branch: @branch, user: @member, in_time: Time.zone.now.beginning_of_day - 2.days)
    SportsWearRental.create!(order: now.order, start_date: Date.current, end_date: Date.current + 9)

    get admin_user_path(@member)
    assert_response :success
    assert_select '#user_enrolls_card tbody tr', { count: 1, text: %r{수강중.*헬스 / 정기권.*1개월.*30,000.*30,000}m }
    assert_select '#user_pts_card tbody tr', { count: 1, text: /개인.*박강사.*10회.*1회.*9회.*5,000.*500,000/m }
    assert_select '#user_accounts_card tbody tr', 5
    assert_select '#user_accounts_card', { text: /남의과목/, count: 0 }
    assert_select '#user_locker_card .badge', '2'
    assert_select '#user_locker_card dd', /여자락커 2/
    assert_select '#user_check_in_card dd', '2회'
    assert_select '#user_check_in_card dd', /23:00/
    assert_select '#user_wear_card dl', 1
    assert_select "#user_enrolls_card .card-tools a[href='#{new_admin_enroll_path(user_id: @member, member: 1)}']"
    assert_select '.translation_missing', 0

    assert now.finish(end_on: Date.current, refund: { Payment::CASH => 4_000 }), now.errors.full_messages.inspect
    get admin_home_accounts_path(@member)
    assert_select '#user_account_list tbody tr', 8
    assert_select '#user_account_list tbody tr:first-child', /출금.*환불.*여자락커.*-.*4,000/m
    get admin_home_accounts_path(@other)
    assert_select '#user_account_list tbody tr', { count: 1, text: /남의과목/ }
  end

  private

  def course(title, period_type_id, category: nil)
    Course.create!(product: Product.create!(branch: @branch, title: title, price: 30_000, product_category: category), period_type_id: period_type_id)
  end

  def sell(course, member: @member, **attributes)
    enroll = Enroll.new({ user_id: member.id, course_id: course.id, quantity: 1, start_date: Date.current, end_date: Date.current + 29, price: 30_000, payment_method: 'card', transaction_date: Date.current }.merge(attributes))
    assert enroll.save_sale(@branch.id), enroll.errors.full_messages.inspect
    enroll
  end

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end
end
