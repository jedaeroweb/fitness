class Admin::NoticesController < Admin::AdminController
  include Admin::ListType

  before_action :set_notice, only: [:show, :edit, :update, :destroy]

  # GET /notices
  # GET /notices.json
  def index
    set_list_type('list')
    set_per_page

    condition = { branch_id: session[:branch_id], enable: true }

    @notice_count = Notice.where(condition).count
    @notices = Notice.where(condition).preload(:admin, :notice_content).page(params[:page]).per(@per_page).order('id desc')

    respond_to do |format|
      format.html # index.html.erb
      format.json { render json: @notices }
    end
  end

  # GET /notices/1
  # GET /notices/1.json
  def show
  end

  # GET /notices/new
  def new
    @notice = Notice.new
    @notice.build_notice_content
  end

  # GET /notices/1/edit
  def edit
  end

  # POST /notices
  # POST /notices.json
  def create
    @notice = Notice.new(notice_params.merge(admin_id: current_admin.id))

    respond_to do |format|
      if @notice.save
        format.html { redirect_to [:admin, @notice], notice: t(:message_success_create) }
        format.json { render :show, status: :created, location: @notice }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @notice.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /notices/1
  # PATCH/PUT /notices/1.json
  def update
    respond_to do |format|
      if @notice.update(notice_params)
        format.html { redirect_to [:admin, @notice], notice: t(:message_success_update) }
        format.json { render :show, status: :ok, location: @notice }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @notice.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /notices/1
  # DELETE /notices/1.json
  def destroy
    @notice.destroy
    respond_to do |format|
      format.html { redirect_to admin_notices_url, status: :see_other, notice: t(:message_success_delete) }
      format.json { head :no_content }
    end
  end

  private

  # Use callbacks to share common setup or constraints between actions.
  def set_notice
    @notice = Notice.where(branch_id: session[:branch_id], enable: true).find(params[:id])
  end

  # Never trust parameters from the scary internet, only allow the white list through.
  def notice_params
    params.require(:notice).permit(:title, :enable, notice_content_attributes: [:content]).merge(branch_id: session[:branch_id])
  end
end
