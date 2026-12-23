require 'test_helper'
require 'test_helpers/admin_setup'

class AdminReservationsTest < ActionDispatch::IntegrationTest
  include AdminSetup
  include ActiveJob::TestHelper

  setup do
    travel_to Time.zone.local(2026, 12, 23, 9, 30)
    @branch = create_branch('b1')
    create_sales_masters
    { 1 => 'month', 2 => 'week', 3 => 'day', 4 => 'count' }.each { |id, title| PeriodType.find_or_create_by!(id: id) { |t| t.title = title } }
    @trainer = Admin.create!(branch: @branch, name: '박강사', is_trainer: true, commission_rate: 40)
    @member = create_member(@branch, '김회원')
    @pt = Course.create!(product: Product.create!(branch: @branch, title: 'PT 10회', price: 500_000), lesson_period: 10, period_type_id: 4)
    @enroll = create_enroll(@pt, 10)
    log_in(@user = create_admin(@branch))
  end

  test 'pt reservation uses one session and gives it back when deleted' do
    assert_equal Date.new(2027, 6, 22), @enroll.end_date
    get new_admin_reservation_path(user_id: @member.id, manager_id: @trainer.id, date: '2026-12-24', time: '10:00')
    assert_select '#reservation_time option[selected]', '10:00'
    assert_select '#reservation_manager_id option[selected]', '박강사'
    assert_select '#reservation_enroll_id option', /PT 10회 · 남은 횟수 10회/

    book
    assert_redirected_to admin_reservations_path(date: '2026-12-24')
    reservation = Reservation.last
    assert_equal [Time.zone.local(2026, 12, 24, 10), Time.zone.local(2026, 12, 24, 10, 50), 'waiting', 9], [reservation.start_time, reservation.end_time, reservation.status, @enroll.remaining]

    patch finish_admin_reservation_path(reservation, status: 'complete')
    # 50만원 / 10회 x 40%
    assert_equal ['complete', 20_000, 9], [reservation.reload.status, reservation.commission, @enroll.remaining]
    get edit_admin_reservation_path(reservation)
    assert_redirected_to admin_reservation_path(reservation)
    patch finish_admin_reservation_path(reservation, status: 'no_show')
    assert_equal ['no_show', nil, 9], [reservation.reload.status, reservation.commission, @enroll.remaining]
    patch finish_admin_reservation_path(reservation, status: 'bad')
    assert reservation.reload.no_show?

    delete admin_reservation_path(reservation)
    assert_equal [false, 10], [reservation.reload.enable, @enroll.remaining]
    get admin_reservation_path(reservation)
    assert_response :not_found
  end

  test 'sessions cannot be overbooked and the enrollment cannot shrink below them' do
    3.times { |i| book(date: "2026-12-#{24 + i}") }
    patch admin_enroll_path(@enroll), params: { enroll: { quantity: 2, price: 100_000 } }
    assert_response :unprocessable_entity
    assert_match '이미 예약한 3회', response.body
    @enroll.update_columns(quantity: 3)
    assert_no_difference('Reservation.count') { book(date: '2026-12-28') }
    assert_select '#error_explanation li', /남은 횟수가 없습니다/
    # 이미 예약한 것은 횟수가 0 이어도 고칠 수 있다.
    patch admin_reservation_path(Reservation.last), params: { reservation: { time: '11:30', user_id: 0 } }
    assert_equal ['11:30', @member.id], [Reservation.last.time, Reservation.last.user_id]
  end

  test 'rejects wrong members, trainers, enrollments and times' do
    other_branch = create_branch('b2')
    staff = Admin.create!(branch: @branch, name: '직원')
    stranger = create_member(other_branch, '남의회원')
    friend = create_member(@branch, '이회원')
    monthly = create_enroll(Course.create!(product: Product.create!(branch: @branch, title: '1달', price: 1000)), 1)
    [{ user_id: stranger.id }, { user_id: friend.id }, { manager_id: staff.id }, { manager_id: '' }, { enroll_id: monthly.id }, { enroll_id: '' }, { time: '25:00' }, { date: '' },
     { reservation_type: 'x' }, { progress_time: 7 }].each do |wrong|
      assert_no_difference('Reservation.count', wrong.inspect) { book(**wrong) }
      assert_response :unprocessable_entity
      assert_select '#error_explanation li', { minimum: 1 }, wrong.inspect
      assert_select '#error_explanation .translation_missing', 0
      assert_no_match(/translation missing/i, response.body)
    end
    # PT 가 아니면 수강이나 강사가 없어도 된다.
    assert_difference('Reservation.count') { book(reservation_type: 'Counsel', manager_id: staff.id, user_id: friend.id) }
    assert_nil Reservation.last.enroll_id
  end

  test 'day, week and month calendars, trainer filter and excel' do
    other = Admin.create!(branch: @branch, name: '최강사', is_trainer: true)
    book(date: '2026-12-23')
    book(date: '2026-12-21', manager_id: other.id)
    book(date: '2026-12-01', reservation_type: 'OT', content: '=1+1')
    Reservation.create!(branch: create_branch('b2'), user: create_member(Branch.last, '남의회원'), reservation_type: 'OT', date: '2026-12-23', time: '10:00')

    get admin_reservations_path
    assert_select '#main-menu li.active', /예약/
    assert_equal %w[주문 예약 상품], css_select('#main-menu .menu-list > li > a').map { |a| a.text[/[가-힣]+/] }[2, 3]
    assert_select '.reservation-table.day tbody tr', 19
    assert_select '.slot', { count: 1, text: /김회원/ }
    get admin_reservations_path(view: 'week')
    assert_select '.reservation-table thead th', 8
    assert_select '.slot', 2
    get admin_reservations_path(view: 'week', trainer: other.id)
    assert_select '.slot', { count: 1, text: /최강사/ }
    get admin_reservations_path(view: 'month')
    assert_equal %w[1건 1건 1건], css_select('.month-day strong').map(&:text)
    assert_select '#reservation_list li', 3
    %w[2026-99-99 x].each { |bad| get(admin_reservations_path(date: bad, view: bad, trainer: bad)) && assert_response(:success) }

    get admin_reservations_path(view: 'month', format: :xlsx)
    assert_equal Mime[:xlsx].to_s, response.media_type
    get admin_home_reservations_path(@member)
    assert_select '#user_reservations tbody tr', 3
    get admin_enrolls_path
    assert_select '#enroll_list td', /10회\s+\(남은 횟수 8회\)/
  end

  test 'overlapping reservations of one manager are allowed with a notice' do
    book
    assert_nil flash[:alert]
    follow_redirect!
    book(time: '10:30')
    assert_equal '담당자에게 같은 시간에 다른 예약이 있습니다. 확인하세요.', flash[:alert]
    follow_redirect!
    book(time: '12:00')
    assert_nil flash[:alert]
  end

  test 'lower roles follow the closing date, membership and completion rules' do
    set_role 'operator'
    assert_no_difference('Reservation.count') { book }
    assert_select '#error_explanation li', /기간제 수강이 없습니다/
    create_enroll(Course.create!(product: Product.create!(branch: @branch, title: '3달', price: 1000), lesson_period: 3), 3)
    assert_difference('Reservation.count') { book }
    reservation = Reservation.last
    patch finish_admin_reservation_path(reservation, status: 'complete')
    assert_response :forbidden
    assert reservation.reload.waiting?

    # 지난달 예약은 매월 10일까지만 바꿀 수 있다.
    travel_to Time.zone.local(2027, 1, 10, 9)
    patch admin_reservation_path(reservation), params: { reservation: { content: '수정' } }
    assert_equal '수정', reservation.reload.content
    travel_to Time.zone.local(2027, 1, 11, 9)
    get edit_admin_reservation_path(reservation)
    assert_redirected_to admin_reservation_path(reservation)
    delete admin_reservation_path(reservation)
    assert reservation.reload.enable
    set_role 'administrator'
    delete admin_reservation_path(reservation)
    assert_not reservation.reload.enable
  end

  test 'a reader sees only own reservations and cannot change them' do
    book
    mine = Reservation.create!(branch: @branch, user: @member, manager: @user.admin, reservation_type: 'OT', date: '2026-12-24', time: '15:00')
    set_role 'reader'
    get admin_reservations_path(date: '2026-12-24', trainer: @trainer.id)
    assert_select '.slot', { count: 1, text: /상담사/ }
    assert_select '.slot-add, [name=trainer]', 0
    get admin_reservation_path(Reservation.first)
    assert_response :not_found
    [[:post, admin_reservations_path], [:delete, admin_reservation_path(mine)], [:patch, finish_admin_reservation_path(mine, status: 'complete')], [:get, enrolls_admin_reservations_path]].each do |verb, path|
      send(verb, path, params: { reservation: { user_id: @member.id } })
      assert_response :forbidden, path
    end
    @user.admin.update!(is_fc: true)
    get admin_reservations_path(date: '2026-12-24')
    assert_select '.slot', 2
  end

  test 'the member is told by push about a new and a canceled reservation' do
    MessageSendType.find_or_create_by!(id: 2) { |t| t.title = 'Push' }
    book(date: '2026-12-25')
    assert_no_enqueued_jobs # 앱이 없는 회원
    UserDevice.create!(user: @member, token: 'token-1')
    book(date: '2026-12-26')
    assert_no_enqueued_jobs # 푸시 설정이 없음
    assert_equal '예약했습니다', flash[:notice]

    sent = with_fcm do
      get admin_reservations_path(locale: 'en')
      book
      assert_match(/push notification/, flash[:notice])
      assert_equal 0, Message.count # 저장할 때는 기다리지 않는다.
      perform_enqueued_jobs
      get admin_reservations_path(locale: 'ko')
      reservation = Reservation.last
      patch admin_reservation_path(reservation), params: { reservation: { content: '메모' } }
      assert_no_enqueued_jobs
      perform_enqueued_jobs { delete admin_reservation_path(reservation) }
      perform_enqueued_jobs { book(reservation_type: 'Counsel') }

      # 지난 시간의 예약과 이미 끝난 예약은 알리지 않는다.
      book(date: '2026-12-22')
      delete admin_reservation_path(Reservation.last)
      book(date: '2026-12-22', reservation_type: 'OT')
      Reservation.last.finish('complete')
      delete admin_reservation_path(Reservation.last)
      assert_no_enqueued_jobs
    end
    assert_equal [['수업예약', '2026년 12월 24일 10:00에 수업이 예약되었습니다'], ['수업예약 취소', '2026년 12월 24일 10:00 수업이 취소되었습니다'], ['예약', '2026년 12월 24일 10:00에 예약되었습니다']], sent
    assert_equal [[@member.id]] * 3, Message.order(:id).map(&:user_ids)
    assert_equal @user.admin.id, Message.last.message_sender.admin_id
    assert Message.last.message_results.sole.success?
  end

  test 'the member is told when the time changes, and only then' do
    MessageSendType.find_or_create_by!(id: 2) { |t| t.title = 'Push' }
    UserDevice.create!(user: @member, token: 'token-1')
    book
    reservation = Reservation.last
    change = ->(**values) { patch admin_reservation_path(reservation), params: { reservation: values } }
    sent = with_fcm do
      change.(date: '2026-12-24', time: '10:00', progress_time: 30, content: '메모')
      change.(time: '25:00')
      assert_response :unprocessable_entity
      assert_no_enqueued_jobs
      perform_enqueued_jobs { change.(date: '2026-12-26', time: '11:30') }
      assert_match(/푸시 알림/, flash[:notice])
      perform_enqueued_jobs { change.(time: '12:00', reservation_type: 'Etc') }
      # 지난 시간으로 바로잡는 것은 알리지 않는다.
      change.(date: '2026-12-22')
      assert_no_enqueued_jobs
    end
    assert_equal [['수업예약 변경', '수업 시간이 2026년 12월 24일 10:00에서 2026년 12월 26일 11:30(으)로 변경되었습니다'],
                  ['예약 변경', '예약 시간이 2026년 12월 26일 11:30에서 2026년 12월 26일 12:00(으)로 변경되었습니다']], sent
  end

  test 'a push failure does not undo the reservation' do
    MessageSendType.find_or_create_by!(id: 2) { |t| t.title = 'Push' }
    UserDevice.create!(user: @member, token: 'token-1')
    with_fcm(error: true) { assert_difference('Reservation.count') { perform_enqueued_jobs { book } } }
    assert_redirected_to admin_reservations_path(date: '2026-12-24')
    assert_not Message.last.message_results.sole.success?
  end

  private

  # 실제로 보내지 않고 [제목, 내용] 을 모은다.
  def with_fcm(error: false)
    sent = []
    original, saved = MessageApi.method(:post), ENV['FCM_CREDENTIALS_FILE']
    MessageApi.define_singleton_method(:post) do |_url, body, _headers = {}|
      raise MessageApi::Error, 'timeout' if error

      sent << JSON.parse(body)['message']['notification'].values_at('title', 'body') if body.is_a?(String)
      Net::HTTPOK.new('1.1', '200', 'OK').tap { |response| response.define_singleton_method(:body) { { access_token: 'a' }.to_json } }
    end
    Tempfile.create('fcm') do |file|
      file.write({ project_id: 'p', client_email: 'a@b.c', private_key: OpenSSL::PKey::RSA.new(2048).to_pem }.to_json)
      file.flush
      ENV['FCM_CREDENTIALS_FILE'] = file.path
      yield
    end
    sent
  ensure
    MessageApi.define_singleton_method(:post, original)
    ENV['FCM_CREDENTIALS_FILE'] = saved
  end

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end

  def create_member(branch, name) = User.create!(branch: branch, name: name, phone: "010#{User.count.to_s.rjust(8, '0')}")

  def create_enroll(course, quantity)
    enroll = Enroll.new(user_id: @member.id, course_id: course.id, trainer_id: @trainer.id, quantity: quantity, period_type_id: course.period_type_id, start_date: Date.current,
                        price: course.product.price, payment_method: 'card', transaction_date: Date.current)
    enroll.end_date = enroll.period_end
    assert enroll.save_sale(@branch.id), enroll.errors.full_messages.inspect
    enroll
  end

  def book(**changes)
    post admin_reservations_path, params: { reservation: { user_id: @member.id, manager_id: @trainer.id, enroll_id: @enroll.id, reservation_type: 'PT', date: '2026-12-24', time: '10:00', progress_time: 50 }.merge(changes) }
  end

  def set_role(name)
    RoleAdmin.find_by(admin: @user.admin).update!(role: Role.find_or_create_by!(role: name) { |r| r.title = name })
  end
end
