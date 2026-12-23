class Admin::MessageContentsController < Admin::AdminController
  before_action :set_message, only: [:show]

  # GET /message_contents/1
  # GET /message_contents/1.json
  def show
  end

  private

  # Use callbacks to share common setup or constraints between actions.
  def set_message
    @message = Message.where(branch_id: session[:branch_id]).find(params[:id])
  end
end
