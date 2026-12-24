# 관리자메뉴의 "권한관리". 역할(role_id)이나 직원 한 명(employee_id)의 권한을 정한다.
class Admin::PermissionsController < Admin::AdminController
  skip_load_and_authorize_resource
  before_action -> { authorize! :manage, Permission }
  before_action :set_subject
  helper_method :subject_params

  # GET /admin/permissions
  def show
    return if @subject.nil?

    @allowed = Permission.of(@subject, company_id)
    @base = Permission.base_of(@subject, company_id)
  end

  # PATCH /admin/permissions
  def update
    checked = params.fetch(:permissions, {}).permit(Permission::FEATURES.keys.index_with { [] }).to_h
    Permission.replace(subject!, company_id, checked)
    redirect_to admin_permissions_path(subject_params), status: :see_other, notice: t(:message_success_update)
  end

  # DELETE /admin/permissions
  # 기본값으로 되돌린다.
  def destroy
    Permission.where(company_id: company_id, subject: subject!).delete_all
    redirect_to admin_permissions_path(subject_params), status: :see_other, notice: t('permissions.reset_done')
  end

  private

  def company_id
    @current_branch.company_id
  end

  # 최고관리자의 권한은 바꿀 수 없으므로 고를 수도 없다.
  def set_subject
    @roles = Role.ranked(company_id).reject(&:super?)
    @by_employee = params[:employee_id].present? || params[:by] == 'employee'
    if @by_employee
      @employees = Admin.where(branch_id: @current_branch.id, enable: true).joins(:role).where.not(roles: { role: Role::RANKS.first }).preload(:role).order(:name, :id)
      @subject = params[:employee_id].present? ? @employees.find(params[:employee_id]) : @employees.first
    else
      @subject = params[:role_id].present? ? @roles.find { |role| role.id == params[:role_id].to_i } : @roles.first
      raise ActiveRecord::RecordNotFound if @subject.nil? && params[:role_id].present?
    end
  end

  # 저장할 때는 누구의 권한인지 꼭 있어야 한다.
  def subject!
    raise ActiveRecord::RecordNotFound if params.values_at(:role_id, :employee_id).all?(&:blank?)

    @subject
  end

  def subject_params
    @by_employee ? { employee_id: @subject } : { role_id: @subject }
  end
end
