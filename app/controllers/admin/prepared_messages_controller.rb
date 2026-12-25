class Admin::PreparedMessagesController < Admin::AdminController
  include Admin::ListType

  before_action :set_prepared_message, only: [:show, :edit, :update, :destroy, :toggle_enable]

  # GET /facilities
  # GET /facilities.json
  def index
    set_list_type('list')
    set_per_page

    condition = { branch_id: session[:branch_id] }

    @prepared_message_count = PreparedMessage.where(condition).count
    @prepared_messages = PreparedMessage.where(condition).preload(:prepared_message_content).page(params[:page]).per(@per_page).order('id desc')
  end

  # GET /facilities/1
  # GET /facilities/1.json
  def show
  end

  # GET /facilities/new
  def new
    @prepared_message = PreparedMessage.new
    @prepared_message.build_prepared_message_content
  end

  # GET /facilities/1/edit
  def edit
  end

  # POST /facilities
  # POST /facilities.json
  def create
    @prepared_message = PreparedMessage.new(prepared_message_params)

    respond_to do |format|
      if @prepared_message.save
        format.html { redirect_to [:admin, @prepared_message], notice: t(:message_success_create) }
        format.json { render :show, status: :created, location: @prepared_message }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @prepared_message.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /facilities/1
  # PATCH/PUT /facilities/1.json
  def update
    respond_to do |format|
      if @prepared_message.update(prepared_message_params)
        format.html { redirect_to [:admin, @prepared_message], notice: t(:message_success_update) }
        format.json { render :show, status: :ok, location: @prepared_message }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @prepared_message.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH /prepared_messages/1/toggle_enable
  # 목록과 상세의 사용/미사용 스위치
  def toggle_enable
    authorize! :update, @prepared_message
    @prepared_message.update_columns(enable: params[:enable] == '1', updated_at: Time.current)
    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.replace(helpers.dom_id(@prepared_message, :enable), partial: 'admin/catalog/enable_switch', locals: { item: @prepared_message }) }
      format.html { redirect_to admin_prepared_messages_path, status: :see_other, notice: t(:message_success_update) }
    end
  end

  # 메세지를 보낼 때 불러오는 팝업. 사용하는 것만 나온다.
  def select
    params[:per_page] = 10 unless params[:per_page].present?

    condition = { branch_id: session[:branch_id], enable: true }

    @prepared_message_count = PreparedMessage.where(condition).count
    @prepared_messages = PreparedMessage.where(condition).preload(:prepared_message_content).page(params[:page]).per(params[:per_page])
  end

  # DELETE /facilities/1
  # DELETE /facilities/1.json
  def destroy
    @prepared_message.destroy
    respond_to do |format|
      format.html { redirect_to admin_prepared_messages_url, status: :see_other, notice: t(:message_success_delete) }
      format.json { head :no_content }
    end
  end

  private

  # Use callbacks to share common setup or constraints between actions.
  def set_prepared_message
    @prepared_message = PreparedMessage.where(branch_id: session[:branch_id]).find(params[:id])
  end

  # Only allow a list of trusted parameters through.
  def prepared_message_params
    params.require(:prepared_message).permit(:title, :enable, prepared_message_content_attributes: [:content]).merge(branch_id: session[:branch_id])
  end
end
