require 'test_helper'
require 'test_helpers/admin_setup'

class AdminEnrollsTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    create_sales_masters
    { 1 => 'month', 2 => 'week', 3 => 'day' }.each { |id, title| PeriodType.find_or_create_by!(id: id) { |t| t.title = title } }
    @course = create_course(@branch, '헬스', 20_000)
    @member = User.create!(branch: @branch, name: '김회원', phone: '01011112222')
    @trainer = Admin.create!(branch: @branch, name: '박강사', is_trainer: true)
    log_in create_admin(@branch)
  end

  test 'form searches members and shows the chosen one' do
    create_course(create_branch('b2'), '다른지점과목', 1)
    get new_admin_enroll_path
    assert_response :success
    assert_select 'turbo-frame#sale_user #user_select_list a', 2
    assert_select '.form-submit [type=submit][disabled]'
    assert_select '#sale_memo_body[hidden]'
    assert_select '#order_account .picked-text', text: /\(오늘\)/
    assert_select "select[name='enroll[course_id]'] option[data-price='20000']", 1
    assert_select "select[name='enroll[course_id]'] option", 2
    assert_select '.translation_missing', 0

    UserTrainer.create!(user: @member, admin: @trainer)
    get new_admin_enroll_path(user_id: @member.id, course_id: @course.id)
    assert_select '#user_info #user_name', text: '김회원'
    assert_select "input[name='enroll[price]'][value='20000']"
    assert_select "select[name='enroll[trainer_id]'] option[selected][value='#{@trainer.id}']"
  end

  test 'course and trainer given in the address are shown as text' do
    get new_admin_enroll_path(course_id: @course.id, trainer_id: @trainer.id)
    assert_equal ['헬스 (1개월)', '박강사'], css_select('article:not(#order_account) .picked-text').map(&:text)
    assert_select "[hidden] select[name='enroll[course_id]'] option[selected][value='#{@course.id}']"
    assert_select "[hidden] select[name='enroll[trainer_id]'] option[selected][value='#{@trainer.id}']"
    get new_admin_enroll_path(course_id: 0, trainer_id: 0)
    assert_select 'article:not(#order_account) .picked-text', 0
  end

  test 'enrolling saves the order, account and trainer and shows in both lists' do
    assert_difference(['Enroll.count', 'Order.count', 'Account.count', 'EnrollTrainer.count'], 1) do
      enroll(quantity: 3, price: 50_000, trainer_id: @trainer.id, content: '메모')
    end
    assert_redirected_to admin_enrolls_path
    record = Enroll.last
    order = record.order
    assert_equal [60_000, 10_000, 50_000, @branch, @member], [order.total_price, order.total_discount, order.total_payment, order.branch, order.user]
    assert_equal ['메모', [@course.product_id]], [order.order_content.content, order.order_products.pluck(:product_id)]
    assert_equal [[50_000, Account::PURCHASE]], order.accounts.pluck(:account, :account_category_id)

    [admin_home_enrolls_path(@member), admin_enrolls_path].each do |path|
      get path
      assert_response :success
      assert_select '#enroll_list tbody tr', { count: 1, text: /헬스.*박강사.*3개월.*수강중.*50,000/m }, path
      assert_select '.translation_missing', 0
    end
    get admin_orders_path
    assert_response :success
  end

  test 'enrolling and editing return to where they started' do
    back = admin_home_enrolls_path(@member)
    get back
    get css_select('#user_enrolls .card-header a').first['href']
    assert_select 'form input[type=hidden][name=member]'
    assert_select ".form-submit a[href='#{back}']"
    enroll_from_member = ->(**attributes) { enroll(member: 1, **attributes) }
    enroll_from_member.(quantity: 0)
    assert_response :unprocessable_entity
    assert_select 'form input[type=hidden][name=member]'
    enroll_from_member.()
    assert_redirected_to back

    { back => back, admin_enrolls_path => admin_enrolls_path }.each do |from, to|
      get from
      get css_select("#enroll_list a[href*='/edit']").first['href']
      assert_select ".form-submit a[href='#{to}']"
      member = css_select('form input[name=member]').first&.[]('value')
      patch admin_enroll_path(Enroll.last), params: { member: member, enroll: { price: 15_000, payment_method: 'card' } }.compact
      assert_redirected_to to
    end
  end

  test 'after enrolling the list shows the category of the new one when a category was chosen' do
    pt = ProductCategory.create!(branch: @branch, title: 'PT')
    course = create_course(@branch, '개인', 10_000)
    course.product.update!(product_category: pt)
    enroll
    assert_redirected_to admin_enrolls_path
    get admin_enrolls_path(category: 'none')
    enroll(course_id: course.id, price: 10_000)
    assert_redirected_to admin_enrolls_path(category: pt.id)
    follow_redirect!
    assert_select '#enroll_list tbody tr', /개인/
    enroll
    assert_redirected_to admin_enrolls_path(category: 'none')
  end

  test 'the board switches between list and tiles and remembers the choice' do
    pt = ProductCategory.create!(branch: @branch, title: 'PT')
    @course.product.update!(product_category: pt)
    13.times { enroll(trainer_id: @trainer.id) }
    get admin_enrolls_path(category: pt.id, page: 2)
    assert_select '.view-toggle a.active[aria-current=true]', 1
    assert_select '.view-toggle a.active[title=목록형]'
    assert_select '#enroll_list tbody tr', 1
    tiles = css_select('.view-toggle a[title=타일형]').first['href']
    assert_equal "#{admin_enrolls_path}?#{{ category: pt.id, list_type: 'module' }.to_query}", tiles
    get tiles
    assert_select '#enroll_list', 0
    assert_select '.tile-card', { count: 12, text: /헬스.*김회원.*박강사.*수정.*종료/m }
    get admin_enrolls_path
    assert_select '.view-toggle a.active[title=타일형]'
    assert_select '.tile-card', 12
    get admin_enrolls_path(list_type: 'x')
    assert_select '.tile-card', 12
    # 락커대여 게시판의 형식과 회원 화면은 따로다.
    get admin_home_enrolls_path(@member)
    assert_select '#enroll_list tbody tr', 10
    get admin_enrolls_path(list_type: 'list')
    assert_select '#enroll_list tbody tr', 12
    get admin_enrolls_path(per_page: 6)
    get admin_enrolls_path
    assert_select '#enroll_list tbody tr', 6, '고른 개수를 기억한다'
    assert_select '.list-toolbar option[selected]', '6개씩 보기'
  end

  test 'price covers the period of the course' do
    course = create_course(@branch, '3달권', 40_000, lesson_period: 3)
    get new_admin_enroll_path(user_id: @member.id, course_id: course.id)
    assert_select "input[name='enroll[quantity]'][value='3'][step='3'][min='3']"
    assert_select "input[name='enroll[price]'][value='40000']"
    assert_select "input[name='enroll[end_date]'][value='#{Date.current.months_since(3) - 1}']"
    assert_select '#order_account p', text: '40,000원'

    assert_no_difference('Enroll.count') { enroll(course_id: course.id, quantity: 4) }
    assert_select '#error_explanation li', text: '기간 은 3개월 단위로 입력하세요'
    enroll(course_id: course.id, quantity: 6, price: 70_000)
    assert_equal [80_000, 10_000], Enroll.last.order.values_at(:total_price, :total_discount)

    weekly = create_course(@branch, '2주권', 9_000, lesson_period: 2, period_type_id: 2)
    enroll(course_id: weekly.id, quantity: 2, price: 9_000)
    assert_equal ['week', 9_000], [Enroll.last.period_unit, Enroll.last.order.total_price]
  end

  test 'the list is filtered by category and the choice is remembered' do
    health, pt, empty = %w[헬스 PT 필라테스].map { |title| ProductCategory.create!(branch: @branch, title: title) }
    foreign = ProductCategory.create!(branch: create_branch('b9'), title: '남의분류')
    ProductCategory.create!(branch: @branch, title: '락커')
    courses = { health => '정기권', pt => 'PT10', empty => '필라', nil => '분류없는과목' }.to_h do |category, title|
      [category, Course.create!(product: Product.create!(branch: @branch, title: title, price: 10_000, product_category: category))]
    end
    13.times { enroll(course_id: courses[health].id, price: 10_000) }
    enroll(course_id: courses[pt].id, price: 10_000)
    enroll(course_id: courses[nil].id, price: 10_000)
    tabs = -> { css_select('.sub-nav a').map { |a| a.text.squish } }
    active = -> { css_select('.sub-nav a.active').map { |a| a.text.squish } }
    titles = -> { css_select('#enroll_list tbody tr td:nth-child(2)').map(&:text).uniq }

    get admin_enrolls_path
    assert_equal ['전체', '헬스 13', 'PT 1', '필라테스 0', '분류 없음 1'], tabs.call
    assert_equal ['전체'], active.call
    assert_select '.summary', /15/

    get admin_enrolls_path(category: pt.id)
    assert_equal [['PT 1'], ['PT10']], [active.call, titles.call]
    get admin_enrolls_path(category: 'none')
    assert_equal [['분류 없음 1'], ['분류없는과목']], [active.call, titles.call]
    get admin_enrolls_path(category: empty.id)
    assert_select '#enroll_list tbody tr', 1

    get admin_enrolls_path(category: health.id)
    get admin_courses_path
    get admin_enrolls_path
    assert_equal [['헬스 13'], ['정기권']], [active.call, titles.call], '다른 화면에 갔다 와도 유지된다'
    get css_select('.pagination a[href*="page=2"]').first['href']
    assert_equal [['헬스 13'], ['정기권']], [active.call, titles.call]
    assert_select '#enroll_list tbody tr', 1

    get admin_enrolls_path(category: foreign.id)
    assert_equal ['헬스 13'], active.call, '없는 분류는 무시한다'
    get admin_enrolls_path(category: 'all')
    get admin_enrolls_path
    assert_equal ['전체'], active.call
  end

  test 'course form sets the period' do
    get new_admin_course_path
    assert_select "input[name='course[lesson_period]'][value='1']"
    assert_select '.translation_missing', 0
    post admin_courses_path, params: { course: { lesson_period: 6, period_type_id: 1, product_attributes: { title: '6달권', price: 100_000 } } }
    course = Course.last
    assert_equal [6, 1, '6달권'], [course.lesson_period, course.period_type_id, course.product.title]
    get edit_admin_course_path(course)
    assert_select "input[name='course[lesson_period]'][value='6']"
    patch admin_course_path(course), params: { course: { lesson_period: 0 } }
    assert_equal 6, course.reload.lesson_period
  end

  test 'editing keeps the course and member and rewrites the payment' do
    enroll(trainer_id: @trainer.id, content: '무릎 주의')
    record = Enroll.last
    get edit_admin_enroll_path(record)
    assert_response :success
    assert_select '#change_user', 0
    assert_select '#sale_memo_body:not([hidden]) textarea', text: '무릎 주의'
    assert_select '.course_info', text: /헬스/
    @course.product.update!(price: 99_000)
    patch admin_enroll_path(record), params: { enroll: { price: 15_000, payment_method: 'mix', mix_cash: 5_000, mix_card: 10_000, trainer_id: '', end_date: Date.current + 100, user_id: 0, course_id: 0 } }
    assert_redirected_to admin_enrolls_path
    record = Enroll.find(record.id)
    assert_equal [20_000, 15_000, @member.id], [record.order.total_price, record.order.total_payment, record.order.user_id]
    assert_equal({ Payment::CASH => 5_000, Payment::CARD => 10_000 }, record.order.accounts.to_h { |a| [a.account_payments.first.payment_id, a.account] })
    assert_nil record.enroll_trainer
    assert_equal Date.current + 100, record.end_date
  end

  test 'transaction date other than today is kept and shown without today' do
    enroll(transaction_date: Date.current - 3)
    record = Enroll.last
    assert_equal [Date.current - 3], record.order.accounts.pluck(:transaction_date)
    get edit_admin_enroll_path(record)
    assert_select "#order_account [hidden] input[value='#{Date.current - 3}']"
    assert_select '#order_account .picked-text', text: /오늘/, count: 0
    assert_select '#order_account .picked-text', 1
    enroll(transaction_date: '')
    assert_select '#order_account .picked-text', 0
  end

  test 'invalid enrollments leave nothing behind' do
    branch = create_branch('b2')
    foreign = User.create!(branch: branch, name: 'x')
    foreign_trainer = Admin.create!(branch: branch, name: 'x', is_trainer: true)
    [{ user_id: '' }, { user_id: foreign.id }, { course_id: '' }, { course_id: create_course(branch, 'x', 1).id }, { trainer_id: foreign_trainer.id },
     { quantity: 0 }, { price: -1 }, { price: '' }, { start_date: '' }, { end_date: Date.current - 1 }, { transaction_date: '' },
     { payment_method: 'mix', mix_cash: 1, mix_card: 1 }].each do |bad|
      assert_no_difference(['Enroll.count', 'Order.count', 'Account.count', 'OrderProduct.count'], bad.inspect) { enroll(**bad) }
      assert_response :unprocessable_entity, bad.inspect
      assert_select '#error_explanation li', { minimum: 1 }, bad.inspect
      assert_select '#error_explanation', { text: /translation missing/i, count: 0 }, bad.inspect
    end
  end

  test 'other branches and readers are refused' do
    enroll
    record = Enroll.last
    log_in create_admin(create_branch('b3'), email: 'b3@example.com')
    get edit_admin_enroll_path(record)
    assert_response :not_found
    log_in create_admin(@branch, email: 'rd@example.com', role: 'reader')
    get admin_enrolls_path
    assert_select '#enroll_list .btn', 0
    get new_admin_enroll_path
    assert_response :forbidden
  end

  test 'an enrollment is ended with a refund, then really deleted, and the payment records stay' do
    enroll(price: 30_000, content: '메모', trainer_id: @trainer.id, start_date: Date.current - 10, end_date: Date.current + 20)
    record = Enroll.last
    back = admin_home_enrolls_path(@member)
    get back
    assert_equal %w[수정 종료], buttons
    assert_select '#enroll_list td', /#{Date.current - 10} ~ #{Date.current + 20}/
    assert_select '#enroll_list del', 0
    # 끝나기 전에는 주소로도 지울 수 없다.
    assert_no_difference('Enroll.count') { delete admin_enroll_path(record) }
    assert_equal '아직 끝나지 않은 수강은 삭제할 수 없습니다. 먼저 종료해 주세요', flash[:alert]

    get back
    get css_select("#enroll_list a[data-action='click->modal#open']").find { |a| a.text == '종료' }['href'], params: { popup: true }
    assert_select "#sale_finish_form[data-payment-all-value='30000'][data-payment-calculated-value='20000']", /헬스/
    assert_select "[hidden] #finish_end_date[value='#{Date.current}'][max='#{Date.current + 20}']"
    assert_select '#finish_end_date_button', /\(오늘\)/
    assert_select '.translation_missing', 0
    [{ end_date: Date.current + 21 }, { end_date: Date.current - 11 }, { end_date: '' }, { end_date: Date.current, insert_refund: 1, price: 30_001, payment_method: 'cash' },
     { end_date: Date.current, insert_refund: 1, price: 5_000, payment_method: 'mix', mix_cash: 1, mix_card: 2 }].each do |bad|
      assert_no_difference(['Account.count', 'OrderEnd.count']) { patch finish_admin_enroll_path(record), params: bad, headers: { referer: back } }
      assert_redirected_to back
      assert flash[:alert].present? && flash[:alert].exclude?('translation'), bad.inspect
    end
    assert_difference({ 'Account.count' => 2, 'OrderEnd.count' => 1 }) do
      patch finish_admin_enroll_path(record), headers: { referer: back },
                                              params: { member: 1, end_date: Date.current, insert_refund: 1, price: 20_000, payment_method: 'mix', mix_cash: 5_000, mix_card: 15_000 }
    end
    assert_redirected_to back
    assert_equal '수강을 종료했습니다', flash[:notice]
    assert_equal [:ended, Date.current, Date.current + 20, Date.current], record.reload.then { |r| [r.status, r.end_date, *r.order.order_ends.sole.then { |e| [e.origin_end_datetime.to_date, e.change_end_datetime.to_date] }] }
    assert_equal [20_000, [0]], record.order.accounts.where(account_category_id: Account::REFUND).then { |list| [list.sum(:account), list.pluck(:income).uniq] }

    assert_no_difference(['Account.count', 'OrderEnd.count']) { patch finish_admin_enroll_path(record), params: { end_date: Date.current, insert_refund: 1, price: 1_000, payment_method: 'cash' } }
    assert_equal '이미 종료한 수강입니다', flash[:alert]
    [[:get, edit_admin_enroll_path(record)], [:patch, admin_enroll_path(record)], [:get, finish_admin_enroll_path(record)]].each do |verb, path|
      send(verb, path)
      assert_response :not_found, path
    end

    [admin_enrolls_path, back].each do |path|
      get path
      assert_equal %w[삭제], buttons
      assert_select '#enroll_list .badge', '종료'
      assert_select '#enroll_list td', /#{Date.current - 10} ~ #{Date.current} #{Date.current + 20}/
      assert_select '#enroll_list del', { text: (Date.current + 20).to_s, count: 1 }
    end
    assert_difference({ 'Enroll.count' => -1, 'Order.count' => -1, 'OrderEnd.count' => -1, 'OrderProduct.count' => -1, 'OrderContent.count' => -1, 'EnrollTrainer.count' => -1, 'Account.count' => 0 }) do
      delete css_select('#enroll_list a[data-turbo-method=delete]').first['href'], headers: { referer: back }
    end
    assert_redirected_to back
    [back, admin_home_accounts_path(@member), admin_accounts_path, admin_user_path(@member)].each do |path|
      get path
      assert_response :success, path
    end
    assert_select '#user_accounts_card', /30,000/
  end

  test 'an enrollment is over after its last day or once it is ended, and then counts nowhere as in use' do
    enroll(start_date: Date.current - 1, end_date: Date.current)
    record = Enroll.last
    assert_equal :using, record.status
    travel(1.day) { assert_equal [:ended, []], [record.status, Enroll.open_on(Date.current).to_a] }

    assert_equal [record], Enroll.open_on(Date.current).to_a
    assert record.finish(end_on: Date.current)
    assert_empty Enroll.open_on(Date.current)
    # 어제는 다니던 회원이다.
    travel(1.day) { assert_equal [record], Enroll.open_on(Date.current - 2).to_a }
    assert_empty FcMembers.unassigned(@branch.id, { status: 'available' })
    get admin_user_path(@member)
    assert_select '#user_enrolls_card tbody tr', /진행 중인 수강이 없습니다/
    [admin_searches_path, admin_no_fcs_path, admin_check_ins_path].each do |path|
      get path
      assert_response :success, path
    end
  end

  test 'an end date in the future can be chosen up to the original one' do
    enroll
    record = Enroll.last
    # 아직 끝난 것이 아니지만 종료 기록은 남긴다.
    assert_difference('OrderEnd.count', 1) do
      patch finish_admin_enroll_path(record), params: { end_date: Date.current + 7, insert_refund: 1, price: 15_000, payment_method: 'cash' }
    end
    assert_match(/종료일을 .*로 바꿨습니다/, flash[:notice])
    assert_equal [Date.current + 7, :using], record.reload.then { |r| [r.end_date, r.status] }
    assert_equal [record], Enroll.open_on(Date.current).to_a
    # 다시 종료할 수 있어도 결제한 금액보다 많이 환불하지 못한다.
    get finish_admin_enroll_path(record, popup: true)
    assert_select "#sale_finish_form[data-payment-all-value='5000'] #refund_price[max='5000']"
    assert_no_difference('Account.count') { patch finish_admin_enroll_path(record), params: { end_date: Date.current, insert_refund: 1, price: 5_001, payment_method: 'cash' } }
    assert_not record.reload.ended?
    patch finish_admin_enroll_path(record), params: { end_date: Date.current, insert_refund: 1, price: 5_000, payment_method: 'cash' }
    assert_equal [:ended, Date.current + 7], record.reload.then { |r| [r.status, r.order.order_ends.last.origin_end_datetime.to_date] }
    assert_equal [Date.current + 29, Date.current + 7], record.order.order_ends.first.then { |e| [e.origin_end_datetime.to_date, e.change_end_datetime.to_date] }
    assert_equal 2, record.order.order_ends.count
  end

  test 'only the end time decides whether an enrollment is over, not the record' do
    enroll
    record = Enroll.last
    assert_equal [Time.current.beginning_of_day, (Date.current + 29).end_of_day.change(usec: 0)], [record.start_datetime, record.end_datetime]
    freeze_time do
      assert record.finish(end_on: Date.current)
      assert_equal [Time.current.floor(6)] * 2, [record.reload.end_datetime, record.order.order_ends.sole.change_end_datetime]
    end
    OrderEnd.delete_all
    assert_predicate record.reload, :ended?
    record.order.order_ends.create!(origin_end_datetime: 1.day.from_now, change_end_datetime: 1.day.ago)
    record.update!(end_date: Date.current + 5)
    assert_equal [:using, [record]], [record.reload.status, Enroll.not_ended.to_a]
  end

  test 'a refund of sessions is counted by the sessions left' do
    pt = create_course(@branch, 'PT', 500_000, lesson_period: 10, period_type_id: Course::COUNT)
    enroll(course_id: pt.id, quantity: 10, price: 500_000)
    record = Enroll.last
    3.times { |i| Reservation.create!(branch: @branch, user: @member, manager: @trainer, enroll: record, date: Date.current + 1, time: "1#{i}:00", progress_time: 50, reservation_type: 'PT', status: 'waiting') }
    assert_equal 350_000, record.calculated_refund
    assert record.finish(end_on: Date.current)
    # 종료한 수강으로는 더 예약할 수 없다.
    more = Reservation.new(branch: @branch, user: @member, manager: @trainer, enroll: record, date: Date.current + 2, time: '10:00', progress_time: 50, reservation_type: 'PT', status: 'waiting')
    assert_not more.valid?
    assert more.errors.include?(:enroll_id)
  end

  test 'a reserved enrollment is cancelled right away with its period kept in the record, and one past its period is deleted' do
    enroll(start_date: Date.current + 3)
    reserved = Enroll.last
    get finish_admin_enroll_path(reserved, popup: true)
    assert_select '#finish_end_date', 0
    patch finish_admin_enroll_path(reserved)
    assert_equal [Date.current + 3, Date.current, :ended], reserved.reload.then { |r| [r.start_date, r.end_date, r.status] }
    assert_equal Date.current + 29, reserved.order.order_ends.sole.origin_end_datetime.to_date
    travel(5.days) { assert_empty Enroll.open_on(Date.current) }

    enroll(start_date: Date.current - 30, end_date: Date.current - 1)
    get admin_enrolls_path
    assert_equal %w[삭제 삭제], buttons
    delete admin_enroll_path(Enroll.last)
    assert_equal [reserved], Enroll.all.to_a
  end

  test 'ending and deleting need the permission and the own branch' do
    enroll
    record = Enroll.last
    log_in create_admin(create_branch('b4'), email: 'b4@example.com')
    [[:get, finish_admin_enroll_path(record)], [:patch, finish_admin_enroll_path(record)], [:delete, admin_enroll_path(record)]].each do |verb, path|
      send(verb, path)
      assert_response :not_found
    end
    { 'reader' => [:forbidden, []], 'sub_operator' => [:see_other, []] }.each do |role, (response_code, shown)|
      log_in create_admin(@branch, email: "#{role}@example.com", role: role)
      patch finish_admin_enroll_path(record), params: { end_date: Date.current }
      assert_response response_code
      delete admin_enroll_path(record)
      assert_response :forbidden
      get admin_enrolls_path
      assert_equal shown, buttons
    end
    assert record.reload.ended?
  end

  test 'sports wear rental form opens without a chosen member' do
    get new_admin_sports_wear_rental_path
    assert_response :success
  end

  private

  def buttons = css_select('#enroll_list td:last-child .btn').map(&:text)

  def create_course(branch, title, price, **attributes)
    Course.create!(product: Product.create!(branch: branch, title: title, price: price), **attributes)
  end

  def enroll(member: nil, **attributes)
    post admin_enrolls_path, params: { member: member, enroll: { user_id: @member.id, course_id: @course.id, quantity: 1, start_date: Date.current, end_date: Date.current + 29,
                                                 price: 20_000, payment_method: 'card', transaction_date: Date.current }.merge(attributes) }
  end

  def log_in(user)
    delete destroy_user_session_path
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end
end
