require 'test_helper'
require 'test_helpers/admin_setup'

class AdminMemosTest < ActionDispatch::IntegrationTest
  include AdminSetup

  TABS = %w[enrolls stops locker_rentals sports_wear_rentals check_ins accounts body_indexes memos reservations messages].freeze

  setup do
    @branch = create_branch('b1')
    @member = User.create!(branch: @branch, name: '김회원')
    @other = User.create!(branch: @branch, name: '박회원', phone: '01011112222')
    log_in create_admin(@branch)
  end

  test 'every tab shows the member in the address' do
    TABS.each do |tab|
      [@member, @other].each do |user|
        get "/admin/home/#{tab}/#{user.id}"
        assert_response :success, tab
        assert_select ".sub-nav a[href='#{admin_home_memos_path(user)}']", { count: 1 }, tab
      end
    end
  end

  test 'memos are added, changed and removed on the board' do
    get admin_home_memos_path(@member)
    assert_select "#new_memo[href='#{new_admin_user_content_path(user_id: @member)}'][data-action='click->modal#open']"
    assert_select '#memo_list', 0
    get new_admin_user_content_path(user_id: @member, popup: true)
    assert_select "input[name='user_content[user_id]'][value='#{@member.id}']"

    post admin_user_contents_path, params: { user_content: { user_id: @member.id, content: "<b>첫</b>\n메모" } }
    assert_redirected_to admin_home_memos_path(@member)
    follow_redirect!
    assert_select '#memo_list tbody tr', 1
    assert_select '#memo_list a', text: '<b>첫</b> 메모'
    assert_select '.translation_missing', 0
    get admin_home_memos_path(@other)
    assert_select '#memo_list', 0

    memo = UserContent.sole
    get admin_user_content_path(memo, popup: true)
    assert_select '.modal-body', text: /<b>첫<\/b>/
    patch admin_user_content_path(memo), params: { user_content: { content: '고침', user_id: @other.id } }
    assert_equal ['고침', @member.id], memo.reload.values_at(:content, :user_id)
    patch admin_user_content_path(memo), params: { user_content: { content: ' ' } }
    assert_response :unprocessable_entity
    delete admin_user_content_path(memo)
    assert_redirected_to admin_home_memos_path(@member)
    assert_equal 0, UserContent.count

    post admin_user_contents_path, params: { user_content: { user_id: @member.id, content: '' } }
    assert_response :unprocessable_entity
    assert_select '.alert-danger'
  end

  test 'pages memos separately from the member list and lists order memos' do
    12.times { |i| UserContent.create!(user: @member, content: "메모#{i}") }
    get admin_home_memos_path(@member)
    assert_select '#memo_list tbody tr', 10
    assert_select "a[href*='memo_page=2']"
    get admin_home_memos_path(@member, memo_page: 2)
    assert_select '#memo_list tbody tr', 2
    assert_select '#user-list tbody tr', 2

    product = Product.create!(branch: @branch, title: '락커', price: 1)
    order = Order.create!(branch: @branch, user: @member, order_products_attributes: [{ product_id: product.id }])
    order.create_order_content!(content: '주문에 적은 말')
    get admin_home_memos_path(@member, tab: 'order')
    assert_select '#order_memo_list td', text: '주문에 적은 말'
    assert_select '#order_memo_list td', text: '락커'
  end

  test 'an enrollment memo is written, seen, changed and removed from the enrollment list' do
    create_sales_masters
    course = Course.create!(product: Product.create!(branch: @branch, title: '헬스', price: 1_000))
    sell = ->(user) { Enroll.new(user_id: user.id, course_id: course.id, quantity: 1, start_date: Date.current, end_date: Date.current + 29, price: 1_000, payment_method: 'card', transaction_date: Date.current).tap { |enroll| assert enroll.save_sale(user.branch_id) } }
    11.times { sell[@member] }
    order = sell[@member].order
    list = admin_home_enrolls_path(@member)

    get list
    assert_select '#enroll_list th', '메모'
    links = css_select("#enroll_list a.btn-primary[data-action='click->modal#open']")
    assert_equal [new_admin_order_content_path(order_id: order.id), '입력'], [links.first['href'], links.first.text]
    get new_admin_order_content_path(order_id: order.id, enroll_page: 2, popup: true)
    assert_select '.modal-header', /김회원 · 헬스/
    assert_select "input[name=enroll_page][value='2']"
    post admin_order_contents_path, params: { order_content: { order_id: order.id, content: ' ' } }
    assert_response :unprocessable_entity
    post admin_order_contents_path, params: { enroll_page: 2, order_content: { order_id: order.id, content: "<b>무릎</b> 주의" } }
    assert_redirected_to admin_home_enrolls_path(@member, enroll_page: 2)

    memo = order.reload.order_content
    get list
    assert_select "#enroll_list a.btn-secondary[href='#{admin_order_content_path(memo)}']", '보기'
    assert_select '#enroll_list a', { text: '입력', count: 9 }
    get admin_order_content_path(memo, popup: true)
    assert_select '.modal-body', /<b>무릎<\/b> 주의/
    assert_select '.modal-footer a', '수정'
    assert_select '.modal-footer button', '삭제'
    get new_admin_order_content_path(order_id: order.id)
    assert_redirected_to admin_order_content_path(memo)
    assert_no_difference('OrderContent.count') { post admin_order_contents_path, params: { order_content: { order_id: order.id, content: '덮어쓰기' } } }
    assert_equal '<b>무릎</b> 주의', memo.reload.content

    other = sell[@member].order
    patch admin_order_content_path(memo), params: { order_content: { content: '고침', order_id: other.id } }
    assert_redirected_to list
    assert_equal ['고침', order.id], memo.reload.values_at(:content, :order_id)
    get edit_admin_enroll_path(order.enrolls.first)
    assert_select 'textarea', '고침'
    get admin_enrolls_path
    assert_select '#enroll_list th', { text: '메모', count: 0 }

    log_in create_admin(@branch, email: 'rd@example.com', role: 'reader')
    get admin_order_content_path(memo, popup: true)
    assert_select '.modal-footer .btn', 1
    delete admin_order_content_path(memo)
    assert_response :forbidden

    log_in create_admin(create_branch('b2'), email: 'other@example.com')
    [[:get, new_admin_order_content_path(order_id: other.id)], [:get, admin_order_content_path(memo)], [:delete, admin_order_content_path(memo)]].each do |verb, path|
      send(verb, path)
      assert_response :not_found, path
    end
    post admin_order_contents_path, params: { order_content: { order_id: other.id, content: 'x' } }
    assert_response :not_found

    log_in User.find_by!(email: 'rd@example.com').tap { |user| user.admin.role_admin.update!(role: Role.find_by!(title: 'super_administrator')) }
    delete admin_order_content_path(memo)
    assert_redirected_to list
    assert_nil order.reload.order_content
  end

  test 'a locker rental memo works the same and returns to the rentals' do
    create_sales_masters
    locker = create_locker(@branch)
    rental = LockerRental.new(user_id: @member.id, locker_id: locker.id, no: 1, quantity: 1, start_date: Date.current, end_date: Date.current + 29, price: 1_000, payment_method: 'card', transaction_date: Date.current)
    assert rental.save_sale(@branch.id)
    list = admin_home_locker_rentals_path(@member)
    button = -> { get list; css_select("#locker_rental_list a[data-action='click->modal#open']").map { |link| [link['href'], link.text] } }

    assert_equal [[new_admin_order_content_path(order_id: rental.order_id), '입력']], button.()
    get new_admin_order_content_path(order_id: rental.order_id, locker_rental_page: 2, popup: true)
    assert_select '.modal-header', /락커대여 메모\s*김회원 · 여자락커/
    assert_select "input[name=locker_rental_page][value='2']"
    post admin_order_contents_path, params: { locker_rental_page: 2, order_content: { order_id: rental.order_id, content: '열쇠 분실' } }
    assert_redirected_to admin_home_locker_rentals_path(@member, locker_rental_page: 2)
    memo = rental.order.reload.order_content
    assert_equal [[admin_order_content_path(memo), '보기']], button.()
    get admin_order_content_path(memo, popup: true)
    assert_select '.modal-body', /열쇠 분실/
    patch admin_order_content_path(memo), params: { order_content: { content: '찾음' } }
    assert_redirected_to list
    get admin_locker_rentals_path(rental_id: rental.id)
    assert_select '#selected_locker dd', '찾음'
    delete admin_order_content_path(memo)
    assert_redirected_to list
    assert_equal '입력', button.()[0][1]
  end

  test 'other branches and readers are refused' do
    foreign = User.create!(branch: create_branch('b2'), name: 'x')
    memo = UserContent.create!(user: foreign, content: 'x')
    [[:get, admin_home_memos_path(foreign)], [:get, new_admin_user_content_path(user_id: foreign)], [:get, admin_user_content_path(memo)],
     [:delete, admin_user_content_path(memo)]].each do |verb, path|
      send(verb, path)
      assert_response :not_found, path
    end
    post admin_user_contents_path, params: { user_content: { user_id: foreign.id, content: 'x' } }
    assert_response :not_found

    mine = UserContent.create!(user: @member, content: '보기')
    log_in create_admin(@branch, email: 'rd@example.com', role: 'reader')
    get admin_user_content_path(mine)
    assert_response :success
    assert_select '#user_content .btn', 1
    delete admin_user_content_path(mine)
    assert_response :forbidden
  end

  test 'member form opens, saves the first memo and keeps existing relations' do
    get new_admin_user_path
    assert_response :success
    post admin_users_path, params: { user: { name: '새회원', phone: '01099998888', registration_date: '2026-01-01', user_contents_attributes: { '0' => { content: '첫 메모' } } } }
    user = User.find_by!(name: '새회원')
    assert_equal ['첫 메모'], user.user_contents.pluck(:content)

    fc = Admin.create!(branch: @branch, name: 'FC')
    UserFc.create!(user: user, admin: fc)
    UserTrainer.create!(user: user, admin: fc)
    UserGroup.create!(user: user, group: Group.create!(branch: @branch, title: 'VIP'))
    UserAdditional.create!(user: user, company: '회사')
    get edit_admin_user_path(user)
    assert_response :success
    assert_equal [1, 1, 1, 1], [UserFc, UserTrainer, UserGroup, UserAdditional].map { |m| m.where(user_id: user.id).count }
    patch admin_user_path(user), params: { user: { name: '새회원2' } }
    assert_equal ['첫 메모'], user.reload.user_contents.pluck(:content)
  end

  private

  def log_in(user)
    delete destroy_user_session_path
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end
end
