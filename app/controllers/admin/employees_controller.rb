# 직원 화면의 FC 탭: 담당회원, 상담회원 (기본정보는 AdminsController)
class Admin::EmployeesController < Admin::AdminController
  include Admin::PeopleList

  PER_PAGE = 10

  skip_load_and_authorize_resource
  before_action :authorize_admin
  before_action :set_fc
  helper_method :search_params, :other_fcs

  # GET /employees/users/1
  def users
    set_people(members)
    @enrolls = FcMembers.enrolls_for(@people)
  end

  # PATCH /employees/users/1
  # 선택한 회원의 담당FC를 바꾼다.
  def change_users
    ids = selected_ids(members)
    return redirect_with_nothing_selected(:users) if ids.empty?

    changed = UserFc.where(admin_id: @admin.id, user_id: ids)
    new_fc ? changed.update_all(admin_id: new_fc.id) : changed.delete_all
    redirect_to tab_path(:users), status: :see_other, notice: t('employees.changed')
  end

  # GET /employees/counsels/1
  def counsels
    set_people(managed_counsels.includes(:user, :temp_user))
  end

  # PATCH /employees/counsels/1
  # 선택한 상담의 담당자를 바꾼다.
  def change_counsels
    ids = selected_ids(managed_counsels)
    return redirect_with_nothing_selected(:counsels) if ids.empty?

    Counsel.where(id: ids).update_all(manager_id: new_fc&.id, updated_at: Time.current)
    redirect_to tab_path(:counsels), status: :see_other, notice: t('employees.changed')
  end

  private

  def authorize_admin
    authorize! :read, Admin
    authorize! :read, action_name.end_with?('users') ? User : Counsel
    authorize! :update, action_name == 'change_users' ? User : Counsel unless request.get? || request.head?
  end

  def branch_admins
    Admin.where(branch_id: session[:branch_id], enable: true)
  end

  # 탭은 FC 에게만 있으므로 다른 직원은 기본정보로 보낸다.
  def set_fc
    @admin = branch_admins.find(params[:id])
    return redirect_to admin_employee_path(@admin, list_params) unless @admin.is_fc?

    params[:per_page] = PER_PAGE
    set_admin_list
  end

  def set_people(scope)
    @people = scope.order(id: :desc).page(params[:list_page]).per(PER_PAGE)
    @people_count = @people.total_count
  end

  def members
    FcMembers.search(@admin, search_params)
  end

  def managed_counsels
    Counsel.where(branch_id: @admin.branch_id, manager_id: @admin.id).search(search_params)
  end

  def search_params
    @search_params ||= begin
      keys = action_name.end_with?('users') ? %i[status period] : %i[complete counsel_type]
      params.permit(*keys).to_h.symbolize_keys.compact_blank
    end
  end

  # 전체, 홀수/짝수 페이지 선택에서 따로 뺀 것은 빼고, 따로 고른 것은 더한다.
  # 보낸 id 를 그대로 믿지 않고 이 FC 의 목록에 있는 것만 바꾼다.
  def selected_ids(scope)
    ids = scope.order(id: :desc).ids
    picked = case params[:select_mode]
             when 'all' then ids
             when 'odd', 'even'
               ids.each_slice(PER_PAGE).with_index(1).select { |_, page| page.odd? == (params[:select_mode] == 'odd') }.flat_map(&:first)
             else []
             end
    ids & ((picked - id_list(:unselect_ids)) | id_list(:select_ids))
  end

  def id_list(key)
    Array(params[key]).map(&:to_i)
  end

  def other_fcs
    @other_fcs ||= branch_admins.where(is_fc: true).where.not(id: @admin.id).order(:name)
  end

  # 0 이면 담당 없음
  def new_fc
    return if params[:change_fc_id] == '0'

    @new_fc ||= other_fcs.find(params[:change_fc_id])
  end

  def tab_path(tab)
    back = search_params.merge(list_params)
    tab == :users ? admin_employee_users_path(@admin, back) : admin_employee_counsels_path(@admin, back)
  end

  def redirect_with_nothing_selected(tab)
    redirect_to tab_path(tab), status: :see_other, alert: t('employees.select_people')
  end
end
