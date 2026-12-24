require 'test_helper'
require 'test_helpers/admin_setup'

# SNS로 로그인하고 가입하기
class SnsLoginTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    create_sales_masters
    ServiceLevel.find_or_create_by!(id: ServiceLevel::FREE_ID) { |level| level.title = 'free' }
    ServiceLevel.find_or_create_by!(id: 2) { |level| level.title = 'special' }
    Role.find_or_create_by!(role: 'super_administrator') { |role| role.title = '최고관리자' }
    @providers = Rails.configuration.x.oauth_providers
    Rails.configuration.x.oauth_providers = %i[kakao naver]
  end

  teardown { Rails.configuration.x.oauth_providers = @providers }

  test 'social accounts come first and the email form is behind a button' do
    [new_user_session_path, new_user_registration_path].each do |path|
      get path
      assert_equal %w[/users/auth/kakao /users/auth/naver], css_select('#sns-login form').map { |form| form['action'] }
      assert_select '[data-login-target=noSnsIdParent] button', 'SNS계정 없음'
      assert_select '.panel.d-none[data-login-target=noSnsLogin] form'
    end
    assert_select '.narrow-links a', 1
    get new_user_registration_path(email: 1)
    assert_select '#sns-login', 0
    assert_select '.d-none[data-login-target=noSnsLogin]', 0
    # 비밀번호를 틀리면 이메일 입력칸이 열린 채로 다시 나온다.
    post user_session_path, params: { user: { email: 'x@example.com', password: 'wrong1' } }
    follow_redirect!
    assert_select '#sns-login', 0
    assert_select '#sl_email'
    get new_user_session_path
    assert_select '#sns-login'
  end

  test 'a new social account only needs a center name, and logs in next time' do
    get new_user_registration_path(plan: 'special')
    kakao
    assert_redirected_to new_user_registration_path(sns: 1, plan: 'special')
    follow_redirect!
    assert_select '#sns-login', 0
    assert_select 'input[type=password]', 0
    assert_select '#user_name[value=?]', '김카카오'
    assert_select '#user_email[value=?]', 'kakao@example.com'
    assert_select '#user_plan option[selected][value=special]'

    sign_up(center: '')
    assert_response :unprocessable_entity
    assert_select 'input[name=sns]'
    assert_difference(%w[Company.count User.count UserAuthentication.count], 1) { sign_up }
    assert_redirected_to admin_root_path
    user = User.find_by!(email: 'kakao@example.com')
    assert_nil user.password_digest
    assert_not session.key?(:oauth_signup)

    delete destroy_user_session_path
    assert_no_difference('User.count') { kakao }
    assert_redirected_to admin_root_path

    # 비밀번호가 없으면 현재 비밀번호를 묻지 않고 새로 정할 수 있다.
    get edit_user_registration_path
    assert_select '#user_current_password', 0
    put user_registration_path, params: { user: { password: 'b12345', password_confirmation: 'b12345' } }
    assert user.reload.authenticate('b12345')
    get edit_user_registration_path
    assert_select '#user_current_password'
  end

  test 'the social account cannot be forged or used late' do
    assert_no_difference('User.count') { sign_up(uid: '1', provider: 'kakao') }
    assert_redirected_to new_user_session_path
    kakao
    travel(31.minutes) { assert_no_difference('User.count') { sign_up } }
    assert_redirected_to new_user_session_path
    # SNS 확인 뒤에 이메일로 따로 가입하면 비밀번호가 필요하고 연결하지 않는다.
    kakao
    post user_registration_path, params: { user: { center: 'a', name: 'b', email: 'c@example.com' } }
    assert_response :unprocessable_entity
    assert_no_difference('UserAuthentication.count') { post user_registration_path, params: { user: { center: 'a', name: 'b', email: 'c@example.com', password: PASSWORD } } }
    assert_redirected_to admin_root_path
  end

  test 'an account without an email can still sign up' do
    kakao(email: nil)
    follow_redirect!
    assert_select '#user_email[required]'
    assert_difference('User.count', 1) { sign_up(email: 'typed@example.com') }
  end

  test 'pressing a service without its key tells which key is needed' do
    post '/users/auth/kakao'
    assert_redirected_to new_user_session_path
    assert_match 'KAKAO_KEY', flash[:alert]
    post '/users/auth/github'
    assert_equal I18n.t('auth.oauth.failure'), flash[:alert]
    assert_equal %i[kakao naver google_oauth2 facebook apple], Rails.configuration.x.oauth_keys.keys
  end

  private

  def kakao(email: 'kakao@example.com')
    auth = OmniAuth::AuthHash.new(provider: 'kakao', uid: '77', info: { name: '김카카오', email: email })
    get '/users/auth/kakao/callback', env: { 'omniauth.auth' => auth }
  end

  def sign_up(**changes)
    post user_registration_path, params: { sns: 1, user: { center: '새헬스', name: '김카카오', email: 'kakao@example.com' }.merge(changes) }
  end
end
