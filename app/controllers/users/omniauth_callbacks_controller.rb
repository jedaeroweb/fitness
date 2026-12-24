class Users::OmniauthCallbacksController < ApplicationController
  # Apple은 콜백을 외부 사이트에서 POST로 보낸다. 위조 방지는 OmniAuth의 state 검사가 맡는다.
  skip_forgery_protection only: :create
  skip_before_action :keep_demo_read_only

  def create
    auth = request.env['omniauth.auth']
    return failure if auth.blank? || auth.uid.blank?

    authentication = UserAuthentication.find_for(auth.provider, auth.uid)

    # 같이 쓰는 체험 계정에는 연결하지 않고 새로 로그인한다.
    if user_signed_in? && !demo_session?
      link_to_current_user(auth, authentication)
    elsif authentication&.user&.admin&.working? == false
      redirect_to new_user_session_path, alert: login_blocked_message(authentication.user.admin)
    elsif authentication
      return_to = session[:user_return_to]
      start_new_session_for authentication.user
      redirect_to return_to || (authentication.user.admin ? admin_root_path : root_path)
    elsif auth.info&.email.present? && User.exists?(email: auth.info.email)
      # 이메일만 같다고 자동으로 연결하면 계정을 빼앗길 수 있으므로 직접 로그인한 뒤 연결하게 한다.
      flash[:email_login] = true
      redirect_to new_user_session_path, alert: t('auth.oauth.not_linked')
    else
      # 처음 온 사람은 센터 이름만 더 적으면 가입된다.
      keep_pending_oauth(auth)
      redirect_to new_user_registration_path(sns: 1, plan: session.delete(:signup_plan))
    end
  end

  # 개발 환경에서는 무엇을 넣어야 하는지 알려준다.
  def unavailable
    key = Rails.configuration.x.oauth_keys[params[:provider].to_sym] if Rails.env.local?
    redirect_back_or_to new_user_session_path, alert: key ? t('auth.oauth.key_missing', key: key) : t('auth.oauth.failure'), status: :see_other
  end

  def failure
    redirect_to new_user_session_path, alert: t('auth.oauth.failure')
  end

  private

  def link_to_current_user(auth, authentication)
    if authentication && authentication.user_id != current_user.id
      redirect_to edit_user_registration_path, alert: t('auth.oauth.linked_to_other')
    else
      UserAuthentication.link!(current_user, auth.provider, auth.uid) unless authentication
      redirect_to edit_user_registration_path, notice: t('auth.oauth.linked')
    end
  end
end
