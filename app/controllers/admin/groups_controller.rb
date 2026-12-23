class Admin::GroupsController < Admin::AdminController
  include Admin::MemberPicker

  before_action :set_group, only: [:show, :edit, :update, :destroy, :members]

  # GET /groups
  # 첫 그룹의 회원을 넣고 빼는 화면
  def index
    @group = branch_groups.order(:id).first
    set_panels
    render :show
  end

  # GET /groups/1
  def show
    set_panels
  end

  # PATCH /groups/1/members
  # 고른 회원을 그룹에 넣거나(move=add) 뺀다(move=remove).
  def members
    authorize! :update, @group
    adding = params[:move] == 'add'
    ids = Array(params.dig(:user_ids, adding ? :others : :members))
    count = adding ? @group.add_users(branch_users.where(id: ids)) : @group.remove_users(branch_users.where(id: ids))
    @message = t(adding ? 'groups.added' : 'groups.removed', count: count)

    respond_to do |format|
      format.turbo_stream { set_panels }
      format.html { redirect_to admin_group_path(@group), status: :see_other, notice: @message }
    end
  end

  # GET /groups/new
  def new
    @group = Group.new
  end

  # GET /groups/1/edit
  def edit
  end

  # POST /groups
  # POST /groups.json
  def create
    @group = Group.new(group_params)

    respond_to do |format|
      if @group.save
        format.any(:html, :turbo_stream) { redirect_to admin_group_path(@group), status: :see_other, notice: t(:message_success_create) }
        format.json { render :show, status: :created, location: @group }
      else
        format.turbo_stream { render :invalid, status: :unprocessable_entity }
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @group.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /groups/1
  # PATCH/PUT /groups/1.json
  def update
    respond_to do |format|
      if @group.update(group_params)
        format.any(:html, :turbo_stream) { redirect_to admin_group_path(@group), status: :see_other, notice: t(:message_success_update) }
        format.json { render :show, status: :ok, location: @group }
      else
        format.turbo_stream { render :invalid, status: :unprocessable_entity }
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @group.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /groups/1
  # DELETE /groups/1.json
  def destroy
    @group.destroy
    respond_to do |format|
      format.html { redirect_to admin_groups_path, status: :see_other, notice: t(:message_success_delete) }
      format.json { head :no_content }
    end
  end

  private

  # 그룹 고르기와 옮기기 화면의 두 목록
  def set_panels
    @groups = branch_groups.order(:id).to_a
    return unless @group

    in_group = UserGroup.where(group: @group).select(:user_id)
    @others = panel(:others, branch_users.where.not(id: in_group).includes(:group))
    @members = panel(:members, branch_users.where(id: in_group))
  end

  def panel(side, users)
    users = users.search_person(params.dig(side, :word)).order(:name, :id)
    page = users.page(params.dig(side, :page)).per(50)
    # 마지막 쪽의 회원을 모두 옮기면 그 앞쪽을 보여준다.
    page.out_of_range? && page.total_pages.positive? ? users.page(page.total_pages).per(50) : page
  end

  def branch_groups
    Group.where(branch_id: session[:branch_id], enable: true)
  end

  # Use callbacks to share common setup or constraints between actions.
  def set_group
    @group = branch_groups.find(params[:id])
  end

  # Only allow a list of trusted parameters through.
  def group_params
    params.require(:group).permit(:title, :description).merge(branch_id: session[:branch_id])
  end
end
