class Admin::UsersController < Admin::AdminController
  include Admin::MemberPicker
  include Admin::PeopleList
  include Admin::MemberSummary

  guard_params :admin_id
  before_action :set_user, only: [:show, :edit, :update]
  before_action :set_members, only: [:pick]

  # GET /users/pick
  # 판매 폼 왼쪽의 회원 검색 목록. user_id 를 주면 그 회원의 정보
  def pick
    @user = branch_users.find(params[:user_id]) if params[:user_id].present?
  end

  def select
    params[:per_page] = 10 unless params[:per_page].present?

    condition = { branch_id: session[:branch_id], enable: true }
    like = false

    if params[:search_field].present? and params[:search_word].present?
      case params[:search_field]
      when 'name'
        condition_sql = 'name like ?'
        like = true
      when 'phone'
        condition_sql = 'phone like ?'
        like = true
      end
    end

    if like
      @user_count = User.where(condition).where(condition_sql, '%' + params[:search_word].strip + '%').count
      @users = User.where(condition).where(condition_sql, '%' + params[:search_word].strip + '%').page(params[:page]).per(params[:per_page]).order('id desc')
    else
      @user_count = User.where(condition).count
      @users = User.where(condition).page(params[:page]).per(params[:per_page]).order('id desc')
    end
  end
  # GET /users
  # GET /users.json
  def show
    set_user_list
    @user = User.find(params[:id])
    @user_additional = UserAdditional.find_by_user_id(@user.id)

    set_member_summary
  end

  # GET /users/new
  def new
    @user = User.new
    build_form_parts
    @user.user_contents.build

    if @current_branch_setting.use_unique_number.present?
      p 1
      @user.build_user_unique_number
    end
  end

  # GET /users/1/edit
  def edit
    build_form_parts
    set_user_list

    @user_additional = UserAdditional.find_by_user_id(@user.id)
  end

  # POST /users
  # POST /users.json
  def create
    @user = User.new(user_params)

    respond_to do |format|
      if @user.save
        format.html { redirect_to [:admin, @user], notice: t(:message_success_create) }
        format.json { render :show, status: :created, location: @user }
      else
        build_form_parts
        @user.user_contents.build if @user.user_contents.empty?
        format.html { render action: 'new', status: :unprocessable_entity }
        format.json { render json: @user.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /users/1
  # PATCH/PUT /users/1.json
  def update
    respond_to do |format|
      if @user.update(user_params)
        format.html { redirect_to admin_user_path(@user), notice: t(:message_success_update) }
        format.json { render :show, status: :ok, location: @user }
      else
        # 입력한 값과 오류가 폼에 남게 @user 를 다시 읽지 않는다.
        build_form_parts
        set_user_list
        @user_additional = UserAdditional.find_by_user_id(@user.id)

        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @user.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /users/1
  # DELETE /users/1.json
  # 완전히 지우지 않고 목록에서 숨긴다.
  def destroy
    @user = branch_users.find(params[:id])
    deleted = @user.soft_delete

    respond_to do |format|
      format.html do
        if deleted
          redirect_to admin_root_path, notice: t('people.user_deleted', name: @user.name), status: :see_other
        else
          redirect_to admin_user_path(@user), alert: t('people.employee_account'), status: :see_other
        end
      end
      format.json { head deleted ? :no_content : :unprocessable_entity }
    end
  end

  # PATCH /users/1/field
  # 정보 카드에서 항목 하나(field)를 그 자리에서 고친다. value 가 비어 있으면 없앤다.
  def field
    @user = branch_users.find(params[:id])
    authorize! :update, @user
    return head :bad_request unless MemberField::FIELDS.key?(params[:field])

    @field = MemberField.new(@user, params[:field])
    saved = @field.update(params[:value])
    respond_to do |format|
      format.turbo_stream { render status: saved ? :ok : :unprocessable_entity }
      format.html { redirect_to admin_user_path(@user), status: :see_other, **(saved ? { notice: t(:message_success_update) } : { alert: @field.error }) }
    end
  end

  private

  # Use callbacks to share common setup or constraints between actions.
  def set_user
    @user = User.find(params[:id])
  end

  # 폼이 쓰는 딸린 정보. 이미 있는데 build 하면 저장된 값이 바로 지워지므로 없을 때만 만든다.
  def build_form_parts
    @user.build_user_group unless @user.user_group
    @user.build_user_fc unless @user.user_fc
    @user.build_user_trainer unless @user.user_trainer
    @user.build_user_additional unless @user.user_additional
  end

  # Only allow a list of trusted parameters through.
  def user_params
    group = can?(:read, Group) ? { user_group_attributes: [:group_id] } : {}
    params.require(:user).permit(:name, :phone, :birthday, :gender, :registration_date, :enable, user_unique_number_attributes: [:unique_number], user_fc_attributes: [:admin_id], user_trainer_attributes: [:admin_id], user_additional_attributes: [:visit_route_id, :job_id, :company], **group, user_contents_attributes: [:content]).merge(branch_id: session[:branch_id])
  end
end
