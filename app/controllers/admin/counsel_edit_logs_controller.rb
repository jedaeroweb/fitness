class Admin::CounselEditLogsController < Admin::AdminController
  include Admin::ListType

  before_action :set_counsel_edit_log, only: [:show, :destroy]
  helper_method :search_params

  # GET /counsel_edit_logs
  def index
    set_list_type('list')
    set_per_page

    logs = branch_logs.search(search_params)
    @counsel_edit_log_count = logs.count
    @counsel_edit_logs = logs.includes(:admin, :counsel_edit_log_fields, counsel: [:user, :temp_user])
                             .order(id: :desc).page(params[:page]).per(@per_page)
  end

  # GET /counsel_edit_logs/1
  def show
    @fields = @counsel_edit_log.counsel_edit_log_fields.order(:id)
    admin_ids = @fields.select { |field| %w[admin_id manager_id].include?(field.field) }.flat_map { |field| [field.origin, field.changed_value] }
    @admin_names = Admin.where(id: admin_ids.compact_blank).pluck(:id, :name).to_h
  end

  # DELETE /counsel_edit_logs/1
  def destroy
    @counsel_edit_log.destroy!
    redirect_to admin_counsel_edit_logs_path, status: :see_other, notice: t(:message_success_delete)
  end

  private

  def branch_logs
    CounselEditLog.joins(:counsel).where(counsels: { branch_id: session[:branch_id] })
  end

  def search_params
    @search_params ||= params.permit(*CounselEditLog::SEARCH_PARAMS).to_h.symbolize_keys.compact_blank
  end

  def set_counsel_edit_log
    @counsel_edit_log = branch_logs.find(params[:id])
  end
end
