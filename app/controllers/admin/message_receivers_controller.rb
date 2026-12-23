class Admin::MessageReceiversController < Admin::AdminController
  before_action :set_message_receiver

  # DELETE /message_receivers/1
  # 회원의 메세지 목록에서만 숨기고 발송 기록(받는 사람)은 남긴다.
  def destroy
    @message_receiver.update!(enable: false)
    redirect_to admin_home_messages_path(@message_receiver.user_id), status: :see_other, notice: t(:message_success_delete)
  end

  private

  def set_message_receiver
    @message_receiver = MessageReceiver.joins(:message).where(enable: true, messages: { branch_id: session[:branch_id] }).readonly(false).find(params[:id])
  end
end
