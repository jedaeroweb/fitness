class Admin::BranchesController < Admin::AdminController
  include Admin::ListType

  helper_method :own_branch?

  before_action :set_branch, only: [:show, :edit, :update, :use_group, :destroy]

  # GET /branches
  # GET /branches.json
  def index
    set_list_type('list')
    set_per_page

    @branch_count = company_branches.count
    @branches = company_branches.includes(:branch_setting).page(params[:page]).per(@per_page).order('id desc')
  end

  # GET /branches/1
  # GET /branches/1.json
  def show
  end

  # GET /branches/new
  def new
    @branch = company_branches.new
  end

  # GET /branches/1/edit
  def edit
  end

  # POST /branches
  # POST /branches.json
  def create
    @branch = company_branches.new(branch_params).tap(&:build_default_setting)

    respond_to do |format|
      if @branch.save
        format.html { redirect_to [:admin, @branch], notice: t(:message_success_create) }
        format.json { render :show, status: :created, location: @branch }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @branch.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /branches/1
  # PATCH/PUT /branches/1.json
  def update
    respond_to do |format|
      if @branch.update(branch_params)
        format.html { redirect_to [:admin, @branch], notice: t(:message_success_update) }
        format.json { render :show, status: :ok, location: @branch }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @branch.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH /branches/1/use_group
  # 목록의 스위치. 무료 회사는 바꿀 수 없다.
  def use_group
    raise CanCan::AccessDenied unless @branch.company.use_groups?

    @branch.update_attribute(:use_group, params.require(:branch)[:use_group] == '1')
    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.replace(helpers.dom_id(@branch, :use_group), partial: 'admin/branches/group_switch', locals: { branch: @branch }) }
      format.html { redirect_to admin_branches_path, status: :see_other, notice: t(:message_success_update) }
    end
  end

  # DELETE /branches/1
  # DELETE /branches/1.json
  # 완전히 지우지 않고 목록에서 숨긴다. 자기 지점을 삭제하면 스스로 로그인할 수 없게 되므로 막는다.
  def destroy
    deleted = !own_branch?(@branch) && @branch.soft_delete

    respond_to do |format|
      format.html do
        message = deleted ? { notice: t('branches.deleted', title: @branch.title) } : { alert: t('branches.own_delete') }
        redirect_to admin_branches_path, status: :see_other, **message
      end
      format.json { head deleted ? :no_content : :unprocessable_entity }
    end
  end

  private

  # 자기 회사의 지점만 다룬다.
  def company_branches
    Branch.where(company_id: current_user.branch.company_id, enable: true)
  end

  def own_branch?(branch)
    [session[:branch_id], current_user.branch_id, current_admin.branch_id].include?(branch.id)
  end

  # Use callbacks to share common setup or constraints between actions.
  def set_branch
    @branch = company_branches.find(params[:id])
  end

  # Only allow a list of trusted parameters through.
  def branch_params
    # 무료 회사는 그룹 사용을 바꿀 수 없다.
    use_group = current_user.branch.company.use_groups? ? [:use_group] : []
    params.require(:branch).permit(:title, :phone, *use_group, branch_picture_attributes: [:picture])
  end
end
