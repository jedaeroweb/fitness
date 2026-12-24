require 'test_helper'
require 'test_helpers/admin_setup'

# 첫 화면의 "관리자 체험하기"
class DemoTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    Role.find_or_create_by!(role: 'reader') { |r| r.title = '알바생' }
  end

  test 'the demo is offered above the plans only when the account is ready' do
    get root_path
    assert_select '#demo', 0
    post demo_path
    assert_redirected_to root_path
    assert_raises(ActiveRecord::RecordNotFound) { Demo.create! }

    create_demo
    get root_path
    assert_select '#features + #demo + #pricing'
    assert_select '#demo form[action=?][method=post] button', demo_path, '관리자 체험하기'

    Demo.user.admin.role_admin.update!(role: Role.find_or_create_by!(role: 'administrator') { |r| r.title = 'a' })
    get root_path
    assert_select '#demo', 0
  end

  test 'one click opens the admin screens' do
    start_demo
    assert_redirected_to admin_root_path
    follow_redirect!
    assert_response :success
    assert_select '#message-notice', /샘플 센터/
    [admin_enrolls_path, admin_reservations_path, admin_counsels_path, admin_orders_path].each { |path| get(path) && assert_response(:success, path) }
    get new_admin_user_path
    assert_response :forbidden
    get root_path
    assert_select '#pricing'
  end

  test 'nothing can be changed, even on the member pages' do
    start_demo
    user = Demo.user
    assert_no_difference -> { User.count } do
      delete user_registration_path
      assert_redirected_to root_path
      post admin_users_path, params: { user: { name: 'x' } }
      assert_redirected_to root_path
    end
    follow_redirect!
    assert_select '#message-alert', /조회만/
    patch user_registration_path, params: { user: { name: 'x' } }
    patch admin_user_path(user), params: { user: { name: 'x' } }
    post user_weights_path, params: { user_weight: { weight: 70 } }
    assert_equal ['체험용 계정', 0], [user.reload.name, user.user_weights.count]
    patch field_admin_user_path(user), xhr: true
    assert_response :forbidden
    get new_product_path
    assert_redirected_to new_user_session_path
  end

  test 'visitors can sign up, log in or log out from the demo' do
    create_admin(@branch)
    start_demo
    get new_user_registration_path
    assert_response :success
    post user_session_path, params: { user: { email: 'admin@example.com', password: PASSWORD } }
    assert_equal 'admin@example.com', Session.order(:id).last.user.email
    assert_no_difference(-> { Session.count }) { post demo_path } # 이미 로그인한 직원은 그대로 둔다.
    delete destroy_user_session_path
    post demo_path
    delete destroy_user_session_path
    get admin_root_path
    assert_redirected_to new_user_session_path
  end

  private

  def create_demo
    @branch.update!(sample: 1)
    Demo.create!
  end

  def start_demo
    create_demo
    post demo_path
  end
end
