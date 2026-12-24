# 체험 계정은 여럿이 같이 쓰므로 역할과 상관없이 아무것도 바꾸지 못하게 한다. 모든 화면에 적용된다.
module DemoGuard
  extend ActiveSupport::Concern

  included do
    before_action :keep_demo_read_only
    helper_method :demo_session?
  end

  private

  def demo_session?
    user_signed_in? && current_user.demo?
  end

  def keep_demo_read_only
    return if request.get? || request.head? || !demo_session?
    return head(:forbidden) if request.xhr? || !request.format.html?

    redirect_back_or_to root_path, alert: t('front.demo.read_only'), status: :see_other
  end
end
