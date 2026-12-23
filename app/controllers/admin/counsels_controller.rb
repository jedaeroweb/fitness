class Admin::CounselsController < Admin::AdminController
  include Admin::MemberPicker

  before_action :set_counsel, only: [:show, :edit, :update, :destroy, :change_manager]
  # 주소의 page 는 돌아갈 상담 목록의 쪽이라서 회원 목록은 항상 첫 쪽부터 보여준다.
  before_action -> { set_members(1) }, only: [:new, :create, :edit, :update]
  helper_method :search_params, :managers, :counselors

  # GET /counsels
  def index
    params[:per_page] = 10 unless params[:per_page].present?

    @counsel_count = searched_counsels.count
    list = searched_counsels.includes(:user, :temp_user, :admin, :manager).order(id: :desc)

    respond_to do |format|
      format.html { @counsels = list.page(params[:page]).per(params[:per_page]) }
      format.xlsx do
        send_data CounselExcel.new(list.includes(:counsel_content)).to_s,
                  filename: "#{t(:counsel_list)}.xlsx", type: Mime[:xlsx]
      end
    end
  end

  # GET /counsels/1
  def show
  end

  # GET /counsels/new
  def new
    @counsel = Counsel.new(branch_id: session[:branch_id], registered_date: Date.current, user_id: branch_users.find_by(id: params[:user_id])&.id)
  end

  # GET /counsels/1/edit
  def edit
  end

  # POST /counsels
  def create
    @counsel = Counsel.new(counsel_params)

    if @counsel.save
      redirect_to admin_counsels_path, notice: t(:message_success_create)
    else
      render :new, status: :unprocessable_entity
    end
  end

  # PATCH/PUT /counsels/1
  def update
    @counsel.change_content_required = change_content_required?

    if @counsel.update_with_log(counsel_params, editor: current_admin)
      redirect_to admin_counsels_path(page: params[:page].presence), notice: t(:message_success_update)
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # DELETE /counsels/1
  # 상담 기록은 실제로는 지우지 않는다.
  def destroy
    @counsel.update_columns(enable: false, updated_at: Time.current)
    redirect_to admin_counsels_path, status: :see_other, notice: t(:message_success_delete)
  end

  # PATCH /counsels/1/change_manager
  # 목록에서 담당자만 바로 바꾼다.
  def change_manager
    manager = managers.find_by(id: params[:manager_id]) if params[:manager_id].present?
    @counsel.update_columns(manager_id: manager&.id, updated_at: Time.current)
    redirect_to admin_counsels_path(search_params.merge(page: params[:page].presence)), status: :see_other, notice: t(:message_success_update)
  end

  # POST /counsels/assign_manager
  # 검색된 상담 중 담당자가 없는 상담의 담당자를 한꺼번에 지정한다.
  def assign_manager
    manager = managers.find(params[:manager_id])
    searched_counsels.where(manager_id: nil).then { |scope| Counsel.where(id: scope.pluck(:id)) }
                     .update_all(manager_id: manager.id, updated_at: Time.current)
    redirect_to admin_counsels_path, status: :see_other, notice: t(:message_success_update)
  end

  private

  def searched_counsels
    Counsel.where(branch_id: session[:branch_id]).search(search_params)
  end

  def search_params
    @search_params ||= params.permit(*Counsel::SEARCH_PARAMS).to_h.symbolize_keys.compact_blank
  end

  # 새로 고른 회원은 이 지점 회원만, 이미 저장된 상담은 삭제된 회원도 보여준다.
  def sale_user(counsel)
    counsel.user_id_changed? ? branch_users.find_by(id: counsel.user_id) : counsel.user
  end

  def counselors
    @counselors ||= Admin.where(branch_id: session[:branch_id], enable: true).order(:name)
  end

  def managers
    counselors.where(is_fc: true)
  end

  # 최고관리자가 아니면 수정사유를 적어야 한다.
  def change_content_required?
    !current_admin.role?(:super_administrator)
  end
  helper_method :change_content_required?

  # Use callbacks to share common setup or constraints between actions.
  def set_counsel
    @counsel = Counsel.where(branch_id: session[:branch_id], enable: true).find(params[:id])
  end

  # Only allow a list of trusted parameters through.
  def counsel_params
    params.require(:counsel).permit(:manager_id, :counsel_type, :complete, :question_course, :admin_id, :user_id, :user_name, :user_phone,
                                    :registered_date, :change_content, counsel_content_attributes: [:content]).merge(branch_id: session[:branch_id])
  end
end
