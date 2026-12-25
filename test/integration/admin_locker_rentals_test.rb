require 'test_helper'
require 'test_helpers/admin_setup'

class AdminLockerRentalsTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    create_sales_masters
    @locker = create_locker(@branch)
    @member = User.create!(branch: @branch, name: '김회원', phone: '01011112222')
    log_in create_admin(@branch)
  end

  test 'renting from the member page returns to the list of that member' do
    back = admin_home_locker_rentals_path(@member)
    get back
    assert_select '#locker_rental_list td', '락커 대여 내역이 없습니다.'
    link = css_select('#user_locker_rentals .card-header a').first['href']
    get link
    assert_select "form input[type=hidden][name=member]"
    assert_select ".form-submit a[href='#{back}']"
    form = { user_id: @member.id, locker_id: @locker.id, quantity: 1, start_date: Date.current, end_date: Date.current.months_since(1) - 1, price: 10_000, payment_method: 'card', transaction_date: Date.current }
    post admin_locker_rentals_path, params: { member: 1, locker_rental: form.merge(no: 99) }
    assert_response :unprocessable_entity
    assert_select "form input[type=hidden][name=member]"
    post admin_locker_rentals_path, params: { member: 1, locker_rental: form.merge(no: 2) }
    assert_redirected_to back
    follow_redirect!
    assert_select '#locker_rental_list tbody tr', /여자락커.*2.*사용.*10,000/m

    rental = LockerRental.last
    get edit_admin_locker_rental_path(rental, member: 1)
    patch admin_locker_rental_path(rental), params: { member: 1, locker_rental: { no: 3, price: 10_000, payment_method: 'card' } }
    assert_redirected_to back
    assert rental.reload.finish(end_on: Date.current)
    get back
    assert_select '#locker_rental_list tbody tr', /3.*종료/m
    assert_equal %w[입력 삭제], css_select('#locker_rental_list tbody a').map(&:text), '종료한 대여는 고칠 수 없다'
    get admin_home_locker_rentals_path(User.create!(branch: @branch, name: '다른회원'))
    assert_no_match '여자락커', css_select('#locker_rental_list').text
  end

  test 'the board shows tiles first and can be only a list' do
    LockerBreakdown.create!(locker: @locker, no: 3, description: '문 고장')
    rent = lambda do |no, from, to|
      rental = LockerRental.new(user_id: @member.id, locker: @locker, no: no, quantity: 1, start_date: Date.current + from, end_date: Date.current + to, price: 10_000, payment_method: 'card', transaction_date: Date.current)
      assert rental.save_sale(@branch.id), rental.errors.full_messages.join
      rental
    end
    using = rent.(2, 0, 29)
    reserved = rent.(2, 30, 59)
    unassigned = rent.(4, 0, 9).tap { |rental| rental.update_columns(no: nil) }
    get admin_locker_rentals_path(locker_id: @locker.id, no: 2)
    assert_select '.locker-board article', 5
    assert_select '#locker_status, #selected_locker, #unassigned_rentals', 3
    assert_select '.view-toggle a.active[title=타일형]'

    get css_select('.view-toggle a[title=목록형]').first['href']
    assert_select '.locker-board, #locker_status, #selected_locker, #unassigned_rentals, #locker_buttons, aside .card', 0
    assert_select '.nav-pills a.active', '여자락커'
    rows = css_select('#locker_list tbody tr').to_a
    assert_equal %w[await using reserved breakdown await await using], rows.map { |row| row['data-status'] }
    assert_match(/2.*사용.*김회원.*#{Date.current} ~ #{Date.current + 29}.*10,000/m, rows[1].text)
    assert_match(/미정/, rows[6].text)
    buttons = rows.map { |row| row.css('td:last-child a, td:last-child button').map { |button| button.text.strip } }
    assert_equal [%w[대여 고장등록], ['대여 예약', *%w[재대여 수정 이동 종료]], ['대여 예약', *%w[재대여 수정 이동 종료]], %w[고장해제], %w[대여 고장등록]], buttons.first(5)
    assert_equal %w[수정 이동 종료], buttons.last
    [using, reserved, unassigned].zip(rows.values_at(1, 2, 6)) { |rental, row| assert_equal 1, row.css("a[href='#{edit_admin_locker_rental_path(rental)}']").size }
    assert_select '.translation_missing', 0

    get admin_enrolls_path
    assert_select '.view-toggle a.active[title=목록형]'
    get admin_locker_rentals_path(list_type: 'module')
    assert_select '.locker-board article', 5

    log_in create_admin(@branch, email: 'rd@example.com', role: 'reader')
    get admin_locker_rentals_path(list_type: 'list')
    assert_select '#locker_list tbody tr', 7
    assert_select '#locker_list .btn', 0
  end

  test 'without lockers it asks to register one, and the locker form sets the numbers' do
    @locker.hide
    get admin_locker_rentals_path
    assert_select "a[href='#{new_admin_locker_path}']"
    get new_admin_locker_rental_path
    assert_redirected_to admin_locker_rentals_path

    @locker.product.update!(enable: true)
    get new_admin_locker_path
    assert_select 'input[name="locker[quantity]"]'
    assert_difference('Locker.count', 1) do
      post admin_lockers_path, params: { locker: { quantity: 20, start_no: 1, product_attributes: { title: '새락커', price: 100 } } }
    end
    get edit_admin_locker_path(@locker)
    assert_select 'input[name="locker[quantity]"][value="5"]'
    patch admin_locker_path(@locker), params: { locker: { quantity: 3, start_no: 11, use_not_set: '1' } }
    get admin_locker_rentals_path
    assert_equal %w[locker-11 locker-12 locker-13], css_select('.locker-board article').map { |a| a['id'] }
  end

  test 'member is searched and shown beside the form' do
    foreign = User.create!(branch: create_branch('b2'), name: '김외부', phone: '01099990000')
    get new_admin_locker_rental_path(locker_id: @locker.id, no: 1)
    assert_select 'turbo-frame#sale_user #user_select_list a', 2
    assert_select '.form-submit [type=submit][disabled]'

    { { search_word: '김' } => 1, { search_word: '1111-2222', search_field: 'phone' } => 1, { search_word: '%' } => 0 }.each do |search, count|
      get admin_user_pick_path(search)
      assert_select '#user_select_list a', { count: count }, search.inspect
    end
    get admin_user_pick_path(user_id: @member.id)
    assert_select "turbo-frame#sale_user #user_info[data-user-id='#{@member.id}']", text: /010-1111-2222/
    assert_select '.translation_missing', 0
    get admin_user_pick_path(user_id: foreign.id)
    assert_response :not_found

    get new_admin_locker_rental_path(user_id: @member.id)
    assert_select '#user_info #user_name', text: '김회원'
    assert_select '.form-submit [type=submit]:not([disabled])'
    get new_admin_locker_rental_path(user_id: foreign.id)
    assert_select '#user_info', 0
  end

  test 'member list pages stay in the member panel, also after a failed save' do
    12.times { |i| User.create!(branch: @branch, name: "회원#{i}") }
    get new_admin_locker_rental_path(locker_id: @locker.id, no: 1)
    first = css_select('#sale_user .pagination a').map { |a| a['href'] }
    rent(user_id: '')
    assert_response :unprocessable_entity
    [first, css_select('#sale_user .pagination a').map { |a| a['href'] }].each do |links|
      page2 = links.find { |href| href.include?('page=2') }
      assert page2.start_with?(admin_user_pick_path), page2
      get page2
      assert_select '#user_select_list a', 4
    end
    get admin_user_pick_path(search_word: '회원')
    assert_select ".pagination a[href*='search_word']", { minimum: 1 }
  end

  test 'locker and number given in the address are shown as text' do
    get new_admin_locker_rental_path(locker_id: @locker.id, no: 2)
    assert_equal ['여자락커', '2'], css_select('article:not(#order_account) .picked-text').map(&:text)
    assert_select '[data-picked-field-target=field][hidden] select', 2
    assert_select '#order_account .picked-text', text: /\(오늘\)/
    assert_select "#order_account [hidden] input[name='locker_rental[transaction_date]'][value='#{Date.current}']"
    assert_select "[hidden] select[name='locker_rental[no]'] option[selected][value='2']"

    get new_admin_locker_rental_path
    assert_select 'article:not(#order_account) .picked-text', 0
    get new_admin_locker_rental_path(locker_id: 0, no: 2)
    assert_select 'article:not(#order_account) .picked-text', 0
    [99, nil].each do |no|
      get new_admin_locker_rental_path(locker_id: @locker.id, no: no)
      assert_equal ['여자락커'], css_select('article:not(#order_account) .picked-text').map(&:text)
    end
    LockerBreakdown.create!(locker: @locker, no: 2)
    get new_admin_locker_rental_path(locker_id: @locker.id, no: 2)
    assert_equal ['여자락커'], css_select('article:not(#order_account) .picked-text').map(&:text)
  end

  test 'renting saves the order, the account and shows on the board' do
    get new_admin_locker_rental_path(locker_id: @locker.id, no: 2)
    assert_response :success
    assert_select 'select[name="locker_rental[no]"] option[selected][value="2"]'
    assert_select '.translation_missing', 0

    assert_difference(['LockerRental.count', 'Order.count', 'Account.count'], 1) { rent(no: 2, quantity: 3, price: 27_000, content: '메모') }
    rental = LockerRental.last
    assert_redirected_to admin_locker_rentals_path(locker_id: @locker.id, no: 2, anchor: 'locker-2')
    order = rental.order
    assert_equal [30_000, 3_000, 27_000, @branch, @member], [order.total_price, order.total_discount, order.total_payment, order.branch, order.user]
    assert_equal [@locker.product_id, 27_000, 3], order.order_products.sole.then { |line| [line.product_id, line.price, line.quantity] }
    account = order.accounts.sole
    assert_equal [27_000, 1, Account::PURCHASE, [Payment::CARD]], [account.account, account.income, account.account_category_id, account.payment_ids]

    follow_redirect!
    assert_select '#locker-2[data-status=using]', text: /김회원/
    assert_select '#selected_locker', text: /27,000/
    assert_select '#selected_locker', text: /메모/
    assert_select '.using-count', '1'
    assert_select '.await-count', '4'
    assert_select '.translation_missing', 0

    [admin_orders_path, admin_accounts_path, admin_root_path, admin_users_path, admin_user_path(@member)].each do |path|
      get path
      assert_response :success, path
    end
    get admin_accounts_path
    assert_select '#sales_total td', text: /여자락커/
  end

  test 'mixed payments are saved separately and must match the price' do
    assert_no_difference(['LockerRental.count', 'Order.count']) do
      rent(no: 1, payment_method: 'mix', mix_cash: 4_000, mix_card: 5_000)
      assert_response :unprocessable_entity
      rent(no: 1, payment_method: 'mix', mix_cash: -1_000, mix_card: 11_000)
      assert_response :unprocessable_entity
    end
    rent(no: 1, payment_method: 'mix', mix_cash: 4_000, mix_card: 6_000)
    assert_equal({ Payment::CASH => 4_000, Payment::CARD => 6_000 }, LockerRental.last.order.accounts.to_h { |a| [a.payment_ids.sole, a.account] })
  end

  test 'invalid rentals leave nothing behind' do
    other = create_branch('b2')
    stranger = User.create!(branch: other, name: '남')
    foreign = create_locker(other)
    LockerBreakdown.create!(locker: @locker, no: 5)
    rent(no: 1)
    counts = -> { [LockerRental.count, Order.count, OrderProduct.count, Account.count, OrderContent.count] }
    before = counts.call
    [{ no: 1 }, { no: 5 }, { no: 6 }, { no: '' }, { no: 0 }, { no: 2, user_id: '' }, { no: 2, user_id: stranger.id }, { no: 2, locker_id: foreign.id },
     { no: 2, locker_id: '' }, { no: 2, quantity: 0 }, { no: 2, price: -1 }, { no: 2, price: '' }, { no: 2, start_date: '' }, { no: 2, transaction_date: '' },
     { no: 2, end_date: Date.yesterday }, { no: 2, payment_method: 'x' }].each do |bad|
      rent(content: 'x', **bad)
      assert_response :unprocessable_entity, bad.inspect
      assert_select '#error_explanation li', { minimum: 1 }, bad.inspect
      assert_select '#error_explanation', { text: /translation missing/i, count: 0 }, bad.inspect
      assert_equal before, counts.call, bad.inspect
    end
  end

  test 'numbers are free again outside of the rented period' do
    rent(no: 1)
    first = LockerRental.last
    options = available(start_date: first.end_date, end_date: first.end_date + 10)
    assert_includes options.at_css('option[value="1"]').text, '사용중'
    assert options.at_css('option[value="1"]')['disabled']
    assert_nil available(start_date: first.end_date + 1, end_date: first.end_date + 10).at_css('option[value="1"]')['disabled']

    get new_admin_locker_rental_path(locker_id: @locker.id, no: 1)
    assert_select "input[name='locker_rental[start_date]'][value='#{first.end_date + 1}']"
    get new_admin_locker_rental_path(from: first.id)
    assert_select "input[name='locker_rental[user_id]'][value='#{@member.id}']"

    rent(no: 1, start_date: first.end_date + 1, end_date: first.end_date + 30)
    reservation = LockerRental.last
    assert_equal :reserved, reservation.status
    get admin_locker_rentals_path(locker_id: @locker.id, no: 1)
    assert_select '#locker-1[data-status=using]', text: /예약있음/
    assert_select 'a.reservation', 1
    get admin_locker_rentals_path(rental_id: reservation.id)
    assert_select "#locker_buttons a[href='#{edit_admin_locker_rental_path(reservation)}']"

    patch finish_admin_locker_rental_path(reservation)
    assert_equal [first.end_date + 1, Date.current, first.end_date + 30], reservation.reload.then { |r| [r.start_date, r.end_date, r.order.order_ends.sole.origin_end_datetime.to_date] }
    assert_equal :ended, reservation.status
  end

  test 'editing replaces the account and keeps the member' do
    rent(no: 1)
    rental = LockerRental.last
    get edit_admin_locker_rental_path(rental)
    assert_select 'input[name="locker_rental[price]"][value="10000"]'
    other = User.create!(branch: @branch, name: '다른회원')
    patch admin_locker_rental_path(rental), params: { locker_rental: { no: 3, price: 8_000, payment_method: 'cash', user_id: other.id, content: '새 메모' } }
    assert_redirected_to admin_locker_rentals_path(locker_id: @locker.id, no: 3, anchor: 'locker-3')
    order = rental.reload.order
    assert_equal [3, @member, 10_000, 2_000, 8_000, '새 메모'], [rental.no, order.user, order.total_price, order.total_discount, order.total_payment, order.order_content.content]
    assert_equal [[8_000, [Payment::CASH]]], order.accounts.map { |a| [a.account, a.payment_ids] }
    assert_equal 8_000, order.order_products.sole.price

    account_id = order.accounts.sole.id
    patch admin_locker_rental_path(rental), params: { locker_rental: { no: 4 } }
    assert_equal account_id, order.reload.accounts.sole.id
    patch admin_locker_rental_path(rental), params: { locker_rental: { no: 9 } }
    assert_response :unprocessable_entity
  end

  test 'moving to another locker changes the ordered product' do
    target = create_locker(@branch, title: '남자락커', use_not_set: true)
    rent(no: 1)
    rental = LockerRental.last
    rent(no: 2)
    get move_admin_locker_rental_path(rental, popup: true)
    assert_select 'option[value="2"][disabled]'
    patch move_admin_locker_rental_path(rental), params: { locker_id: @locker.id, no: 2 }
    assert_equal 1, rental.reload.no
    assert_match(/2번/, flash[:alert])

    patch move_admin_locker_rental_path(rental), params: { locker_id: target.id, no: 0 }
    assert_equal [target, nil], [rental.reload.locker, rental.no]
    assert_equal target.product_id, rental.order.order_products.sole.product_id
    follow_redirect!
    assert_select '#unassigned_rentals a', text: /김회원/
    assert_select '#locker_buttons a', text: '이동'
  end

  test 'finishing frees the locker and records a refund' do
    rent(no: 1, start_date: Date.current - 10, end_date: Date.current + 20)
    rental = LockerRental.last
    get finish_admin_locker_rental_path(rental, popup: true)
    assert_select '#sale_finish_form[data-payment-calculated-value="7000"]'

    [{ end_date: Date.current + 21 }, { end_date: Date.current - 11 }, { end_date: 'x' },
     { end_date: Date.current, insert_refund: 1, price: 10_001, payment_method: 'cash' },
     { end_date: Date.current, insert_refund: 1, price: 0, payment_method: 'cash' },
     { end_date: Date.current, insert_refund: 1, price: 5_000, payment_method: 'mix', mix_cash: 1, mix_card: 2 }].each do |bad|
      assert_no_difference('Account.count') { patch finish_admin_locker_rental_path(rental), params: bad }
      assert_not rental.reload.ended?, bad.inspect
      assert flash[:alert].present?, bad.inspect
    end

    patch finish_admin_locker_rental_path(rental), params: { end_date: Date.current, insert_refund: 1, price: 7_000, payment_method: 'cash' }
    assert_equal [Date.current, Date.current + 20], rental.reload.then { |r| [r.end_date, r.order.order_ends.sole.origin_end_datetime.to_date] }
    refund = rental.order.accounts.find_by!(account_category_id: Account::REFUND)
    assert_equal [7_000, 0, [Payment::CASH]], [refund.account, refund.income, refund.payment_ids]
    follow_redirect!
    assert_select '#locker-1[data-status=await]'
    get edit_admin_locker_rental_path(rental)
    assert_response :not_found
    get admin_order_days_path
    assert_select 'td', text: /-7,000/
    rent(no: 1)
    assert_response :redirect
  end

  test 'a future end date only shortens the rental, also when its locker is broken' do
    rent(no: 1)
    rental = LockerRental.last
    LockerBreakdown.create!(locker: @locker, no: 1)
    assert_difference('OrderEnd.count', 1) { patch finish_admin_locker_rental_path(rental), params: { end_date: Date.current + 3 } }
    assert_equal [Date.current + 3, :using, [rental]], rental.reload.then { |r| [r.end_date, r.status, LockerRental.active.to_a] }
    # 직원이 이미 종료했으므로 그날이 지나면 번호가 빈다.
    travel(4.days) { assert_equal [:ended, []], [rental.reload.status, LockerRental.active.to_a] }
    # 그 뒤 기간을 다시 늘렸으면 다시 종료해야 빈다.
    rental.update_columns(end_datetime: LockerRental.end_of(Date.current + 9))
    travel(10.days) { assert_equal [:expired, [rental]], [rental.reload.status, LockerRental.active.to_a] }
  end

  test 'expired rentals stay until they are finished' do
    rent(no: 1, start_date: Date.current - 40, end_date: Date.current - 10)
    get admin_locker_rentals_path(locker_id: @locker.id, no: 1, order: 'expired')
    assert_select '.locker-board > div:first-child #locker-1[data-status=expired]'
    assert_select '#locker_buttons a', text: '대여'
    patch finish_admin_locker_rental_path(LockerRental.last), params: { end_date: Date.current - 10 }
    assert_equal [:ended, Date.current - 10], LockerRental.last.then { |r| [r.status, r.end_date] }
    get admin_locker_rentals_path(locker_id: @locker.id)
    assert_select '#locker-1[data-status=await]'
  end

  test 'on the member page a rental is ended with a refund and then really deleted' do
    rent(no: 1, price: 20_000, quantity: 2, content: '메모')
    record = LockerRental.last
    back = admin_home_locker_rentals_path(@member)
    get back
    assert_equal %w[수정 종료], buttons
    assert_no_difference('LockerRental.count') { delete admin_locker_rental_path(record) }
    assert_equal '아직 끝나지 않은 대여는 삭제할 수 없습니다. 먼저 종료해 주세요', flash[:alert]

    get finish_admin_locker_rental_path(record, member: 1, popup: true)
    assert_select '#sale_finish_form input[name=member]'
    assert_difference({ 'Account.count' => 1, 'OrderEnd.count' => 1 }) do
      patch finish_admin_locker_rental_path(record), headers: { referer: back }, params: { member: 1, end_date: Date.current, insert_refund: 1, price: 20_000, payment_method: 'card' }
    end
    assert_redirected_to back
    patch finish_admin_locker_rental_path(record), params: { end_date: Date.current }
    assert_equal '이미 종료한 대여입니다', flash[:alert]
    get back
    assert_select '#locker_rental_list del', { text: (Date.current.months_since(1) - 1).to_s, count: 1 }

    # 기간만 지난 대여는 종료하지 않아도 지울 수 있고, 지우면 번호가 빈다.
    rent(no: 2, start_date: Date.current - 40, end_date: Date.current - 10)
    get back
    assert_equal %w[삭제 수정 삭제], buttons
    delete admin_locker_rental_path(LockerRental.last)
    get admin_locker_rentals_path(locker_id: @locker.id)
    assert_select '.locker-board [data-status=await]', 5

    assert_difference({ 'LockerRental.count' => -1, 'Order.count' => -1, 'OrderEnd.count' => -1, 'OrderContent.count' => -1, 'Account.count' => 0 }) { delete admin_locker_rental_path(record) }
    assert_redirected_to back
    get admin_order_days_path
    assert_select 'td', text: /-20,000/
  end

  test 'breakdowns block a number until removed' do
    get new_admin_locker_breakdown_path(locker_id: @locker.id, no: 3, popup: true)
    assert_select 'input[name="locker_breakdown[no]"][value="3"]'
    2.times { post admin_locker_breakdowns_path, params: { locker_breakdown: { locker_id: @locker.id, no: 3, description: '문 고장' } } }
    post admin_locker_breakdowns_path, params: { locker_breakdown: { locker_id: @locker.id, no: 99 } }
    get admin_locker_rentals_path(locker_id: @locker.id, no: 3)
    assert_select '#locker-3[data-status=breakdown]', text: /문 고장/
    delete admin_locker_breakdown_path(LockerBreakdown.sole)
    assert_equal 0, LockerBreakdown.count
  end

  test 'other branches and readers cannot touch rentals' do
    rent(no: 1)
    rental = LockerRental.last
    log_in create_admin(@branch, email: 'rd@example.com', role: 'reader')
    get admin_locker_rentals_path(locker_id: @locker.id, no: 1)
    assert_response :success
    assert_select '#locker_buttons', 0
    get new_admin_locker_rental_path
    assert_response :forbidden
    patch finish_admin_locker_rental_path(rental), params: { end_date: Date.current }
    assert_response :forbidden

    delete admin_locker_rental_path(rental)
    assert_response :forbidden
    log_in create_admin(@branch, email: 'so@example.com', role: 'sub_operator')
    get admin_home_locker_rentals_path(@member)
    assert_equal %w[수정 종료], buttons
    delete admin_locker_rental_path(rental)
    assert_response :forbidden

    log_in create_admin(create_branch('b2'), email: 'b2@example.com')
    [[:delete, admin_locker_rental_path(rental)], [:get, edit_admin_locker_rental_path(rental)], [:patch, move_admin_locker_rental_path(rental)], [:patch, finish_admin_locker_rental_path(rental)],
     [:get, available_admin_locker_rentals_path(locker_id: @locker.id)], [:get, new_admin_locker_breakdown_path(locker_id: @locker.id, no: 1)]].each do |verb, path|
      send(verb, path)
      assert_response :not_found, path
    end
    assert_not rental.reload.ended?
  end

  test 'tiles show every locker and the list opens the page of the picked one' do
    @locker.update!(quantity: 30)
    numbers = -> { css_select('.locker-board article, #locker_list tbody tr').map { |item| item['id'][/\d+/].to_i } }
    get admin_locker_rentals_path(per_page: 6, page: 3)
    assert_equal (1..30).to_a, numbers.call
    assert_select '.list-toolbar select, .pagination', 0
    get admin_locker_rentals_path(list_type: 'list')
    assert_equal (1..12).to_a, numbers.call
    get admin_locker_rentals_path(locker_id: @locker.id, page: 3)
    assert_equal (25..30).to_a, numbers.call
    get admin_locker_rentals_path(locker_id: @locker.id, no: 20, per_page: 6)
    assert_equal (19..24).to_a, numbers.call
    assert_select '.pagination a[href*="no="], .pagination a[href*="per_page"]', 0
    assert_select ".pagination a[href*='locker_id=#{@locker.id}']"
    get admin_locker_rentals_path(per_page: 1000)
    assert_equal (1..6).to_a, numbers.call, '고른 개수를 기억하고, 없는 개수는 무시한다'
  end

  test 'every board lets you choose how many to see' do
    paths = [admin_enrolls_path, admin_orders_path, admin_order_days_path, admin_search_ys_path, admin_sports_wear_rentals_path, admin_course_categories_path, admin_counsels_path, admin_searches_path, admin_courses_path, admin_lockers_path,
             admin_sports_wears_path, admin_products_path, admin_messages_path, admin_prepared_messages_path, admin_notices_path, admin_error_reports_path, admin_counsel_edit_logs_path, admin_branches_path, admin_jobs_path,
             admin_visit_routes_path, admin_roles_path, admin_no_fcs_path]
    paths.each do |path|
      get path
      assert_response :success, path
      assert_equal ['6개씩 보기', '12개씩 보기', '18개씩 보기', '24개씩 보기'], css_select('select#per_page option').map(&:text), path
      assert_select 'select#per_page option[selected]', '12개씩 보기', path
      get path, params: { per_page: 18 }
      get path
      assert_select 'select#per_page option[selected]', '18개씩 보기', path
    end
    get admin_counsels_path(search_word: '김', page: 2)
    assert_select '.per-page input[type=hidden][name=search_word][value=김]', 1
    assert_select '.per-page input[name=page]', 0
  end

  private

  def buttons = css_select('#locker_rental_list td:last-child .btn').map(&:text)

  def log_in(user)
    delete destroy_user_session_path
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end

  def rent(**attributes)
    post admin_locker_rentals_path, params: { locker_rental: {
      user_id: @member.id, locker_id: @locker.id, quantity: 1, start_date: Date.current, end_date: Date.current.months_since(1) - 1,
      price: 10_000, payment_method: 'card', transaction_date: Date.current
    }.merge(attributes) }
  end

  def available(**query)
    get available_admin_locker_rentals_path(locker_id: @locker.id, **query)
    Nokogiri::HTML.fragment(response.parsed_body['options'])
  end
end
