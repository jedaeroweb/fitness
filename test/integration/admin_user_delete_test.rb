require 'test_helper'
require 'test_helpers/admin_setup'

class AdminUserDeleteTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    @login = create_admin(@branch)
    @kim = User.create!(branch: @branch, name: '김하나', phone: '01000003001', user_additional_attributes: { company: '하나상사' })
    @memo = UserContent.create!(user: @kim, content: '무릎 주의')
  end

  test 'a deleted member disappears from the lists but every record stays' do
    create_sales_masters
    @locker = create_locker(@branch)
    @member = @kim
    log_in @login
    get admin_user_path(@kim)
    assert_no_match '락커', css_select('#user_info_card .danger').first['data-turbo-confirm']
    rent(no: 2)
    @order = LockerRental.last.order
    get admin_user_path(@kim)
    assert_match '사용 중인 락커', css_select('#user_info_card .danger').first['data-turbo-confirm']
    assert_no_difference([-> { User.count }, -> { LockerRental.active.count }, -> { Account.count }, -> { UserContent.count }, -> { Order.count }, -> { UserAdditional.count }]) do
      delete admin_user_path(@kim)
    end
    assert_redirected_to admin_root_path
    assert_equal [false, @kim.id, '01000003001'], [@kim.reload.enable, @order.reload.user_id, @kim.phone]
    follow_redirect!
    assert_select '.alert', { count: 1, text: /김하나 회원이 삭제되었습니다/ }
    [admin_root_path, admin_searches_path, admin_user_pick_path, admin_check_ins_path(search_word: '김하나')].each do |path|
      get path
      assert_response :success, path
      assert_select "a[href*='/#{@kim.id}']", { count: 0, text: /김하나/ }, path
    end
    get admin_locker_rentals_path
    assert_select '#locker-2[data-status=using]', /김하나/
    # 예전 기록에서 들어오면 볼 수는 있고 고치거나 지울 수는 없다.
    get admin_user_path(@kim)
    assert_select '#user_info_card .badge', '삭제된 회원'
    assert_select '#user_info_card .card-tools', 0
    delete admin_user_path(@kim)
    assert_response :not_found
  end

  test 'the phone number of a deleted member can be used again' do
    log_in @login
    attributes = { name: '김하나', phone: @kim.phone }
    post admin_users_path, params: { user: attributes }
    assert_response :unprocessable_entity
    delete admin_user_path(@kim)
    assert_difference('User.count') { post admin_users_path, params: { user: attributes } }
    assert_not @kim.reload.update(enable: true), '같은 번호의 회원이 둘이 되면 안 된다'
  end

  test 'an account of an employee, a member of another branch and a reader are refused' do
    log_in @login
    delete admin_user_path(@login)
    assert_redirected_to admin_user_path(@login)
    assert @login.reload.enable
    other = User.create!(branch: create_branch('b2'), name: '다른지점', phone: '01000003002')
    delete admin_user_path(other)
    assert_response :not_found
    assert other.reload.enable

    delete destroy_user_session_path
    log_in create_admin(@branch, email: 'reader@example.com', role: 'reader')
    get admin_user_path(@kim)
    assert_select '#user_info_card .card-tools', 0
    delete admin_user_path(@kim)
    assert_response :forbidden
    assert @kim.reload.enable
  end

  private

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end

  def rent(**attributes)
    post admin_locker_rentals_path, params: { locker_rental: {
      user_id: @member.id, locker_id: @locker.id, quantity: 1, start_date: Date.current, end_date: Date.current.months_since(1) - 1,
      price: 10_000, payment_method: 'card', transaction_date: Date.current
    }.merge(attributes) }
  end
end
