# 중복 발송이 될 수 있으므로 자동 재시도하지 않는다.
class MessageSmsJob < ApplicationJob
  def perform(message, user_ids, temp_user_ids = [])
    people = User.where(id: user_ids).to_a + TempUser.where(id: temp_user_ids).to_a
    receivers = people.map { |user| [Message.digits(user.phone), user.name] }
    test_mode = MessageApi.test_mode?
    response = AligoClient.new.send_message(sender: message.branch.phone, receivers: receivers,
                                            title: message.title, content: message.message_content.content,
                                            image: message.message_picture&.picture&.read)
    result = message.message_results.create!(
      result_code: response['result_code'].to_i, result_message: response['message'].to_s,
      msg_id: response['msg_id'], msg_type: response['msg_type'],
      success_cnt: response['success_cnt'].to_i, error_cnt: response['error_cnt'].to_i, test_mode: test_mode
    )
    Branch.where(id: message.branch_id).update_all(['point = point - ?', result.fee]) if result.fee.positive?
  rescue MessageApi::Error => e
    message.message_results.create!(result_code: -1, result_message: e.message, msg_type: 'SMS', error_cnt: receivers.size, test_mode: test_mode)
  end
end
