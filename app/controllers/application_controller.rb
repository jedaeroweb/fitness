class ApplicationController < ActionController::Base
  include Authentication

  protect_from_forgery with: :exception
  layout :layout

  before_action :set_locale
  before_action :set_title
  include DemoGuard

  def set_title
    if user_signed_in?
      if current_user.branch_id==1
        @title=t(:title)
      else
        @branch=Branch.find(current_user.branch_id)
        @title=@branch.title
    end
    else
      @title=t(:title)
    end
  end

  def current_ability
    @current_ability ||= UserAbility.new(current_user)
  end

  rescue_from CanCan::AccessDenied do |exception|
    session[:user_return_to] = request.fullpath if request.get?
    redirect_to new_user_session_path, :notice => t(:login_first)
  end

  def set_locale
    # 없는 언어를 주면 무시한다.
    I18n.locale = [params[:locale], session[:locale]].find { |locale| locale.to_s.in?(I18n.available_locales.map(&:to_s)) } || I18n.default_locale
    session[:locale] = I18n.locale
  end

  def layout
    if(params[:no_layout])
      return nil
    else
      return 'application'
    end
  end
end
