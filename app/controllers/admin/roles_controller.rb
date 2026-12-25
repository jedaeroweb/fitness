# 관리자메뉴의 "역할관리". 기본 역할은 보기만 하고, 회사가 만든 역할은 고치고 지울 수 있다.
class Admin::RolesController < Admin::AdminController
  include Admin::ListType

  skip_load_and_authorize_resource
  before_action -> { authorize! :manage, Role }
  before_action :set_role, only: %i[edit update destroy]

  # GET /admin/roles
  def index
    set_list_type('list')
    set_per_page
    @roles = Kaminari.paginate_array(Role.ranked(company_id)).page(params[:page]).per(@per_page)
    @people = RoleAdmin.joins(admin: :branch).where(admins: { enable: true }, branches: { company_id: company_id, enable: true }).group(:role_id).count
  end

  # GET /admin/roles/new
  def new
    @role = Role.new(role: 'sub_operator')
  end

  # GET /admin/roles/1/edit
  def edit
  end

  # POST /admin/roles
  # 만들고 나면 바로 권한을 정하는 화면으로 간다.
  def create
    @role = Role.new(role_params.merge(company_id: company_id))
    return render(:new, status: :unprocessable_entity) unless @role.save

    redirect_to admin_permissions_path(role_id: @role), status: :see_other, notice: t('roles.created', title: @role.title)
  end

  # PATCH /admin/roles/1
  def update
    return render(:edit, status: :unprocessable_entity) unless @role.update(role_params)

    redirect_to admin_roles_path, status: :see_other, notice: t(:message_success_update)
  end

  # DELETE /admin/roles/1
  def destroy
    message = @role.remove ? { notice: t(:message_success_delete) } : { alert: t('roles.in_use') }
    redirect_to admin_roles_path, status: :see_other, **message
  end

  private

  def company_id
    @current_branch.company_id
  end

  def set_role
    @role = Role.where(company_id: company_id, enable: true).find(params[:id])
  end

  def role_params
    params.require(:role).permit(:title, :role)
  end
end
