class Admin::AdminsController < Admin::AdminController
  include Admin::PeopleList

  before_action :set_admin, only: [:show, :edit, :update, :destroy, :field]
  before_action :check_editable, only: [:edit, :update, :destroy, :field]
  before_action :set_admin_list, only: [:index, :show, :edit]

  # GET /employees
  def index
    @admin = @admins.first
  end

  # GET /employees/1
  def show
  end

  # GET /employees/new
  def new
    @admin = Admin.new(branch_id: session[:branch_id], role_id: Role.default('sub_operator')&.id)
  end

  # GET /employees/1/edit
  def edit
  end

  # POST /employees
  def create
    @admin = Admin.new(branch_id: session[:branch_id])

    if @admin.save_employee(admin_params, editor: current_admin)
      redirect_to admin_employee_path(@admin), status: :see_other, notice: t(:message_success_create)
    else
      render :new, status: :unprocessable_entity
    end
  end

  # PATCH/PUT /employees/1
  def update
    if @admin.save_employee(admin_params, editor: current_admin)
      redirect_to admin_employee_path(@admin), status: :see_other, notice: t(:message_success_update)
    else
      set_admin_list
      render :edit, status: :unprocessable_entity
    end
  end

  # DELETE /employees/1
  # 완전히 지우지 않고 목록에서 숨긴다.
  def destroy
    return redirect_to admin_employee_path(@admin), status: :see_other, alert: t('employees.own_delete') unless @admin.deletable_by?(current_admin)

    @admin.soft_delete
    redirect_to admin_employees_path, status: :see_other, notice: t('employees.deleted', name: @admin.name)
  end

  # PATCH /employees/1/field
  # 정보 카드에서 항목 하나(field)를 그 자리에서 고친다. value 가 비어 있으면 없앤다.
  def field
    return head :bad_request unless EmployeeField::FIELDS.key?(params[:field])

    @field = EmployeeField.new(@admin, params[:field], editor: current_admin)
    saved = @field.update(params[:value])
    # 저장하지 못한 값이나 바뀌기 전의 권한이 화면에 남지 않게 다시 읽는다.
    @admin = branch_admins.find(@admin.id)
    respond_to do |format|
      format.turbo_stream { render status: saved ? :ok : :unprocessable_entity }
      format.html { redirect_to admin_employee_path(@admin), status: :see_other, **(saved ? { notice: t(:message_success_update) } : { alert: @field.error }) }
    end
  end

  private

  def branch_admins
    Admin.where(branch_id: session[:branch_id], enable: true)
  end

  def set_admin
    @admin = branch_admins.find(params[:id])
  end

  # 자기보다 높은 등급의 직원은 고칠 수 없다.
  def check_editable
    raise CanCan::AccessDenied unless @admin.editable_by?(current_admin)
  end

  def admin_params
    params.require(:admin).permit(:email, :password, :role_id, :name, :phone, :unique_number, :gender, :birthday, :is_fc, :is_trainer, :commission_rate, :registration_date, :status,
                                  admin_contents_attributes: [:id, :content])
  end
end
