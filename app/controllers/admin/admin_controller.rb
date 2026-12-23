class Admin::AdminController < ApplicationController
  include Admin::BranchGuard

  # 관리자 화면은 검색에 나오지 않게 한다.
  before_action -> { response.set_header('X-Robots-Tag', 'noindex, nofollow') }

  #load_and_authorize_resource except: [:create]
  load_and_authorize_resource
  before_action :set_branch_setting
  before_action :guard_branch
  helper_method :current_admin, :admin_signed_in?

  def current_admin
    current_user&.admin
  end

  def set_branch_setting
    raise CanCan::AccessDenied unless current_admin

    session[:branch_id] = current_branch.id
    @current_branch_setting = BranchSetting.where(branch_id: @current_branch, enable: true).first

    @use_point = false
    @current_branch_setting.branch_setting_payments.each do |bsp|
      if bsp.id == 3
        @use_point = true
      end
    end
  end

  # 옮겨 간 지점은 요청마다 다시 확인한다. 권한이나 서비스 등급이 바뀌었거나 지점이 삭제됐으면 자기 지점으로 돌아온다.
  def current_branch
    return unless current_admin

    moved = session[:branch_id].present? && session[:branch_id] != current_user.branch_id
    @current_branch ||= current_admin.switchable_branches.find_by(id: session[:branch_id]) if moved
    @current_branch ||= Branch.where(id: current_user.branch_id, enable: true).first
  end

  def current_ability
    @current_ability ||= AdminAbility.new(current_admin, current_branch)
  end

  def admin_signed_in?
    current_admin.present?
  end

  rescue_from CanCan::AccessDenied do |_exception|
    if current_admin
      render file: "#{Rails.root}/public/403.html", status: 403, layout: false
    else
      redirect_to new_user_session_path
    end
  end

  def layout
    if params[:no_layout]
      false
    else
      if params[:popup]
        'admin/popup'
      else
        'admin/application'
      end
    end
  end
end
