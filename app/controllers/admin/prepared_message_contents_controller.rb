class Admin::PreparedMessageContentsController < Admin::AdminController
  before_action :set_prepared_message_content, only: [:show]

  # GET /prepared_message_content/1
  # GET /prepared_message_content/1.json
  def show
  end

  private

  # Use callbacks to share common setup or constraints between actions.
  def set_prepared_message_content
    @prepared_message_content = PreparedMessageContent.joins(:prepared_message).where(prepared_messages: { branch_id: session[:branch_id] }).find(params[:id])
  end
end
