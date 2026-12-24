require 'test_helper'

class AuthenticationTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  PASSWORD = 'a12345'.freeze

  setup do
    @branch = create_branch('b1')
    @admin_user = create_admin_user('admin@example.com', @branch)
    @user = User.create!(branch: @branch, name: 'user', email: 'user@example.com', phone: '010-0', password: PASSWORD)
  end

  test 'admin logs in and out' do
    log_in
    assert_redirected_to admin_root_path
    get admin_root_path
    assert_response :success

    assert_difference('Session.count', -1) { delete destroy_user_session_path }
    assert_redirected_to new_user_session_path
    get admin_root_path
    assert_redirected_to new_user_session_path
  end

  test 'email is matched regardless of case and spaces' do
    log_in email: ' Admin@Example.com '
    assert_redirected_to admin_root_path
  end

  test 'wrong password and users without admin are rejected' do
    assert_no_difference('Session.count') { log_in password: 'wrong1' }
    assert_equal I18n.t('auth.sessions.invalid'), flash[:alert]
    assert_no_difference('Session.count') { log_in email: @user.email }
    assert_equal I18n.t('auth.sessions.admin_only'), flash[:alert]
  end

  test 'employees who left or are on leave are told why they cannot log in' do
    UserAuthentication.link!(@admin_user, 'github', '42')
    auth = OmniAuth::AuthHash.new(provider: 'github', uid: '42', info: {})
    { 'R' => /퇴사/, 'L' => /휴직/ }.each do |status, reason|
      @admin_user.admin.update!(status: status)
      attempts = [-> { log_in }, -> { get '/users/auth/github/callback', env: { 'omniauth.auth' => auth } }]
      attempts.each do |attempt|
        assert_no_difference('Session.count', &attempt)
        assert_redirected_to new_user_session_path
        follow_redirect!
        assert_match reason, flash[:alert]
        assert_includes response.body, flash[:alert]
      end
      # 비밀번호를 모르는 사람에게는 상태를 알려주지 않는다.
      log_in password: 'wrong1'
      assert_equal I18n.t('auth.sessions.invalid'), flash[:alert]
    end
    @admin_user.admin.update!(status: 'H')
    log_in
    assert_redirected_to admin_root_path
  end

  test 'login is kept for a month only when asked' do
    log_in
    assert_no_match(/session_id=[^\n]*expires=/i, set_cookie)
    delete destroy_user_session_path
    log_in remember_me: '1'
    assert_match(/session_id=[^\n]*expires=/i, set_cookie)
    travel(32.days) { get admin_root_path }
    assert_redirected_to new_user_session_path
  end

  test 'forged session cookie is ignored' do
    cookies[:session_id] = @admin_user.sessions.create!.id.to_s
    get admin_root_path
    assert_redirected_to new_user_session_path
  end

  test 'selected branch does not leak to the next login' do
    other = create_admin_user('other@example.com', create_branch('b2'))
    log_in
    get admin_root_path
    assert_equal @branch.id, session[:branch_id]
    delete destroy_user_session_path
    log_in email: other.email
    get admin_root_path
    assert_equal other.branch_id, session[:branch_id]
  end

  test 'returns to the requested page after login' do
    get edit_user_registration_path
    assert_redirected_to new_user_session_path
    log_in
    assert_redirected_to edit_user_registration_path
  end

  test 'devise digest with pepper still works and is upgraded' do
    legacy = BCrypt::Password.create("#{PASSWORD}#{LegacyPepperPassword::LEGACY_PEPPER}", cost: 4).to_s
    @admin_user.update_columns(password_digest: legacy)
    log_in password: 'wrong1'
    assert_equal legacy, @admin_user.reload.password_digest
    log_in
    assert_redirected_to admin_root_path
    assert BCrypt::Password.new(@admin_user.reload.password_digest).is_password?(PASSWORD)
  end

  test 'member without password can be registered but cannot log in' do
    member = User.create!(branch: @branch, name: 'm', email: 'm@example.com')
    log_in email: member.email, password: ''
    assert_equal I18n.t('auth.sessions.invalid'), flash[:alert]
  end

  test 'changing password requires the current one and drops other sessions' do
    log_in
    other = @admin_user.sessions.create!
    change = { password: 'b12345', password_confirmation: 'b12345' }
    put user_registration_path, params: { user: change.merge(current_password: 'wrong1') }
    assert_response :unprocessable_entity
    put user_registration_path, params: { user: change.merge(current_password: PASSWORD) }
    assert_redirected_to root_path
    assert @admin_user.reload.authenticate('b12345')
    assert_not Session.exists?(other.id)
    get edit_user_registration_path
    assert_response :success
  end

  test 'password reset by email' do
    get new_user_password_path
    assert_response :success
    assert_enqueued_emails(1) { post user_password_path, params: { user: { email: @admin_user.email } } }
    assert_enqueued_emails(0) { post user_password_path, params: { user: { email: 'none@example.com' } } }

    token = @admin_user.password_reset_token
    assert_includes PasswordsMailer.reset(@admin_user).text_part.body.to_s, '/users/password/edit?token='
    get edit_user_password_path(token: token)
    assert_response :success
    put user_password_path(token: token), params: { user: { password: '', password_confirmation: '' } }
    assert_response :unprocessable_entity
    put user_password_path(token: token), params: { user: { password: 'c12345', password_confirmation: 'c12345' } }
    assert_redirected_to new_user_session_path
    assert @admin_user.reload.authenticate('c12345')
    get edit_user_password_path(token: token)
    assert_redirected_to new_user_password_path
  end

  test 'social login works only for linked accounts' do
    auth = OmniAuth::AuthHash.new(provider: 'github', uid: '42', info: { email: @admin_user.email })
    get '/users/auth/github/callback', env: { 'omniauth.auth' => auth }
    assert_redirected_to new_user_session_path

    log_in
    get '/users/auth/github/callback', env: { 'omniauth.auth' => auth }
    assert_redirected_to edit_user_registration_path
    delete destroy_user_session_path

    get '/users/auth/github/callback', env: { 'omniauth.auth' => auth }
    assert_redirected_to admin_root_path
    get admin_root_path
    assert_response :success
  end

  test 'json never contains the password digest' do
    assert_not_includes @user.to_json, 'password_digest'
    assert_not_includes [@user].to_json, 'password_digest'
  end

  private

  def log_in(email: @admin_user.email, password: PASSWORD, remember_me: '0')
    post user_session_path, params: { user: { email: email, password: password, remember_me: remember_me } }
  end

  def set_cookie
    Array(response.headers['Set-Cookie']).join("\n")
  end

  def create_branch(title)
    payment = Payment.find_or_create_by!(title: 'cash')
    Branch.create!(title: title, company: Company.create!(title: title),
                   branch_setting_attributes: { use_unique_number: true, branch_setting_payments_attributes: [{ payment_id: payment.id }] })
  end

  def create_admin_user(email, branch)
    User.create!(branch: branch, name: 'admin', email: email, phone: email.first(20), password: PASSWORD).tap do |user|
      admin = Admin.create!(branch: branch, name: 'a')
      role = Role.find_or_create_by!(role: 'super_administrator') { |r| r.title = 'r' }
      RoleAdmin.create!(admin: admin, role: role)
      UserAdmin.create!(user: user, admin: admin)
    end
  end
end
