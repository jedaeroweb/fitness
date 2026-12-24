class Users::SessionsController < ApplicationController
  skip_before_action :keep_demo_read_only
  before_action :redirect_if_authenticated, only: [:new, :create]
  rate_limit to: 10, within: 3.minutes, only: :create,
             with: -> { reject_login t('auth.sessions.rate_limited') }

  def new
  end

  def create
    credentials = params.expect(user: [:email, :password, :remember_me])
    user = User.authenticate_by(email: credentials[:email].to_s, password: credentials[:password].to_s)

    if user.nil?
      reject_login t('auth.sessions.invalid')
    elsif user.admin.blank?
      reject_login t('auth.sessions.admin_only')
    elsif !user.admin.working?
      reject_login login_blocked_message(user.admin)
    else
      return_to = session[:user_return_to]
      start_new_session_for user, remember: credentials[:remember_me] == '1'
      redirect_to return_to || admin_root_path, status: :see_other
    end
  end

  def destroy
    terminate_session
    locale = I18n.locale unless I18n.locale == I18n.default_locale
    redirect_to new_user_session_path(locale: locale), notice: t('auth.sessions.signed_out'), status: :see_other
  end

  private

  # 이메일로 로그인하던 사람에게는 SNS 대신 이메일 입력칸을 다시 보여준다.
  def reject_login(message)
    flash[:email_login] = true
    redirect_to new_user_session_path, alert: message
  end
end
