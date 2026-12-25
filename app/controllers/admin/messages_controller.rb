class Admin::MessagesController < Admin::AdminController
  include Admin::ListType

  before_action :set_message, only: [:show, :destroy]
  before_action :set_counsel_search, only: [:new, :create]
  # GET /facilities
  # GET /facilities.json
  def index
    set_list_type('list')
    set_per_page

    condition = { branch_id: session[:branch_id], enable: true }

    @type = params[:type] if Message::SEND_TYPE_IDS.key?(params[:type])
    condition[:message_send_type_id] = Message::SEND_TYPE_IDS[@type] if @type

    @message_count = Message.where(condition).count
    @messages = Message.where(condition).includes(:message_content, :users, :temp_users, :message_results).page(params[:page]).per(@per_page).order('id desc')
  end

  # GET /facilities/1
  # GET /facilities/1.json
  def show
  end

  def new
    @message = Message.new
    @message.build_message_content
    set_selected_users(params[:user_id])
  end

  # POST /facilities
  # POST /facilities.json
  def create
    @message = Message.new(message_params)
    if @counsel_search
      @message.message_send_type_id = Message::SMS
      @message.send_all = 0
      @message.user_ids_to_send = @counsel_people.filter_map(&:first)
      @message.temp_user_ids_to_send = @counsel_people.filter_map(&:last)
    else
      @message.user_ids_to_send = params[:user]
    end

    respond_to do |format|
      if @message.dispatch(current_admin)
        format.html { redirect_to [:admin, @message], dispatch_flash }
        format.json { render json: @message, status: :created, location: [:admin, @message] }
      else
        set_selected_users(params[:user])
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @message.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /facilities/1
  # DELETE /facilities/1.json
  def destroy
    @message.destroy
    respond_to do |format|
      format.html { redirect_to admin_messages_url, status: :see_other, notice: t(:message_success_delete) }
      format.json { head :no_content }
    end
  end

  private

  # Use callbacks to share common setup or constraints between actions.
  def set_message
    @message = Message.where(branch_id: session[:branch_id], enable: true).find(params[:id])
  end

  # 상담 목록에서 "메시지 보내기"로 들어오면 검색된 상담회원에게 보낸다.
  def set_counsel_search
    return if params[:counsel_search].blank?

    @counsel_search = params.permit(*Counsel::SEARCH_PARAMS).to_h.symbolize_keys.merge(counsel_search: 1)
    @counsel_people = Counsel.where(branch_id: session[:branch_id]).search(@counsel_search)
                             .left_joins(:temp_user).distinct.pluck('counsels.user_id', 'temp_users.id')
                             .map { |user_id, temp_user_id| user_id ? [user_id, nil] : [nil, temp_user_id] }.uniq.reject { |pair| pair.none? }
  end

  def set_selected_users(ids)
    @users = User.where(branch_id: session[:branch_id], enable: true, id: Array(ids))
  end

  def dispatch_flash
    results = @message.message_results.reload
    failed = results.reject(&:success?)
    if failed.any?
      { alert: t(:message_send_failed, reason: failed.map(&:result_message).uniq.join(', ')) }
    elsif results.empty?
      { notice: t(:message_sending, count: @message.recipient_count) }
    else
      { notice: t(results.any?(&:test_mode?) ? :message_sent_test : :message_sent, count: @message.recipient_count) }
    end
  end

  # Only allow a list of trusted parameters through.
  def message_params
    params.require(:message).permit(:message_send_type_id, :title, :send_all, message_content_attributes: [:content], message_picture_attributes: [:picture, :picture_cache]).merge(branch_id: session[:branch_id])
  end
end
