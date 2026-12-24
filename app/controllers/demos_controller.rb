# 첫 화면의 "관리자 체험하기"
class DemosController < ApplicationController
  skip_before_action :keep_demo_read_only
  rate_limit to: 10, within: 3.minutes, only: :create,
             with: -> { redirect_to root_path, alert: t('auth.sessions.rate_limited') }

  # POST /demo
  def create
    return redirect_to(admin_root_path, status: :see_other) if user_signed_in? && !demo_session?

    user = Demo.user
    return redirect_to(root_path, alert: t('front.demo.unavailable'), status: :see_other) unless user

    start_new_session_for user unless demo_session?
    redirect_to admin_root_path, notice: t('front.demo.welcome'), status: :see_other
  end
end
