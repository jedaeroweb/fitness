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
    assert_select '#user-list tbody tr', 3

    product = Product.create!(branch: @branch, title: '락커', price: 1)
    order = Order.create!(branch: @branch, user: @member, order_products_attributes: [{ product_id: product.id }])
    order.create_order_content!(content: '주문에 적은 말')
    get admin_home_memos_path(@member, tab: 'order')
    assert_select '#order_memo_list td', text: '주문에 적은 말'
    assert_select '#order_memo_list td', text: '락커'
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
