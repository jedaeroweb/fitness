# Rails 8 기본 인증(bin/rails generate authentication)을 바탕으로 한다.
# 이 앱은 접근 제어를 CanCan으로 하므로 로그인을 전역으로 강제하지 않고,
# 필요한 컨트롤러에서 before_action :require_authentication 을 쓴다.
module Authentication
  extend ActiveSupport::Concern

  REMEMBER_FOR = 1.month

  included do
    helper_method :current_user, :user_signed_in?
  end

  private

  def current_user
    resume_session&.user
  end

  def user_signed_in?
    resume_session.present?
  end

  def require_authentication
    return if resume_session

    session[:user_return_to] = request.fullpath if request.get?
    redirect_to new_user_session_path, alert: t(:login_first)
  end

  # 체험하던 사람은 로그아웃하지 않고 바로 가입하거나 로그인할 수 있다.
  def redirect_if_authenticated
    redirect_to root_path if user_signed_in? && !current_user.demo?
  end

  def resume_session
    Current.session ||= find_session_by_cookie
  end

  def find_session_by_cookie
    Session.find_by(id: cookies.signed[:session_id]) if cookies.signed[:session_id]
  end

  # 퇴사, 휴직, 삭제 상태라서 로그인할 수 없다는 안내
  def login_blocked_message(admin)
    t("auth.sessions.blocked.#{admin.login_block}")
  end

  # remember가 아니면 브라우저를 닫을 때 로그인이 풀린다.
  def start_new_session_for(user, remember: false)
    clear_browser_session
    user.sessions.create!(user_agent: request.user_agent.to_s.first(255), ip_address: request.remote_ip).tap do |new_session|
      Current.session = new_session
      cookie = { value: new_session.id, httponly: true, same_site: :lax }
      cookie[:expires] = REMEMBER_FOR.from_now if remember
      cookies.signed[:session_id] = cookie
    end
  end

  def terminate_session
    resume_session&.destroy
    Current.session = nil
    cookies.delete(:session_id)
    clear_browser_session
  end

  OAUTH_SIGNUP_FOR = 30.minutes

  # 처음 온 SNS 계정. 센터 정보를 받을 때까지 세션에 둔다.
  def keep_pending_oauth(auth)
    session[:oauth_signup] = { 'provider' => auth.provider.to_s, 'uid' => auth.uid.to_s, 'name' => auth.info&.name.to_s.first(60),
                               'email' => auth.info&.email.to_s, 'at' => Time.current.to_i }
  end

  def pending_oauth
    pending = session[:oauth_signup]
    pending if pending && pending['at'] > OAUTH_SIGNUP_FOR.ago.to_i
  end

  # session[:branch_id] 같은 값이 다음 로그인 사용자에게 넘어가지 않도록 비운다.
  def clear_browser_session
    locale = session[:locale]
    reset_session
    session[:locale] = locale if locale
  end
end
