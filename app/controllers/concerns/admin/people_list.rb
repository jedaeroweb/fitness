# 회원, 직원 화면 왼쪽의 목록과 검색
module Admin::PeopleList
  extend ActiveSupport::Concern

  # 다른 사람이나 다른 탭으로 옮겨도 유지하는 값
  LIST_PARAMS = %i[page search_word duty employee_status].freeze
  DUTIES = { 'fc' => :is_fc, 'trainer' => :is_trainer }.freeze

  included do
    helper_method :list_params, :list_search?, :my_users_available?, :my_users_only?, :my_users_cookie, :list_groups, :list_group, :list_ungrouped?, :list_all_groups?
  end

  private

  def list_params
    @list_params ||= params.permit(*LIST_PARAMS).to_h.symbolize_keys.compact_blank
  end

  def list_search?
    list_params.except(:page).any?
  end

  def set_user_list
    scope = User.members.where(branch_id: session[:branch_id], enable: true).search_person(list_params[:search_word])
    scope = scope.where(id: my_user_ids) if my_users_only?
    scope = scope.where(id: UserGroup.where(group: list_group).select(:user_id)) if list_group
    scope = scope.where.not(id: UserGroup.where(group: list_groups).select(:user_id)) if list_ungrouped?
    scope = scope.preload(:user_group) if list_all_groups?
    @users = paginate_people(scope)
    @user_count = @users.total_count
  end

  # 회원 목록의 그룹 탭. 그룹을 쓸 수 없으면 비어 있다.
  def list_groups
    @list_groups ||= can?(:read, Group) ? Group.where(branch_id: session[:branch_id], enable: true).order(:id).to_a : []
  end

  # 고른 그룹. 로그인한 동안 화면을 옮겨도 유지한다. "전체"(group_id=all)이거나 없어진 그룹, 다른 지점의 그룹이면 nil
  def list_group
    list_groups.find { |group| group.id == list_group_id }
  end

  # 그룹이 없는 회원만 보는 "비소속"(group_id=none) 탭
  def list_ungrouped?
    list_group_id == 'none' && list_groups.any?
  end

  # "전체" 탭. 여러 그룹의 회원이 섞여 나오므로 목록에 그룹을 적는다.
  def list_all_groups?
    list_groups.any? && !list_group && !list_ungrouped?
  end

  def list_group_id
    session[:list_group_id] = params[:group_id] == 'none' ? 'none' : params[:group_id].to_i if params[:group_id].present?
    session[:list_group_id]
  end

  def set_admin_list
    scope = Admin.where(branch_id: session[:branch_id], enable: true).search_person(list_params[:search_word])
    duty = DUTIES[list_params[:duty]]
    scope = scope.where(duty => true) if duty
    scope = scope.where(status: list_params[:employee_status]) if Admin::STATUSES.include?(list_params[:employee_status])
    @admins = paginate_people(scope)
    @admin_count = @admins.total_count
  end

  # "내 회원만 보기"는 FC 나 트레이너만 쓴다.
  def my_users_available?
    current_admin.is_fc? || current_admin.is_trainer?
  end

  # 체크한 상태는 화면을 옮겨도 유지되게 쿠키에 적어 둔다. 컴퓨터를 같이 써도 섞이지 않게 계정마다 따로 둔다.
  def my_users_cookie
    "only_my_users_#{current_admin.id}"
  end

  def my_users_only?
    my_users_available? && cookies[my_users_cookie] == '1'
  end

  # FC 는 담당FC 가, 트레이너는 담당강사가 자신인 회원. 둘 다이면 어느 쪽이든
  def my_user_ids
    charges = []
    charges << UserFc if current_admin.is_fc?
    charges << UserTrainer if current_admin.is_trainer?
    charges.flat_map { |charge| charge.where(admin_id: current_admin.id).pluck(:user_id) }
  end

  def paginate_people(scope)
    params[:per_page] = 10 unless params[:per_page].present?
    scope.order(id: :desc).page(params[:page]).per(params[:per_page])
  end
end
