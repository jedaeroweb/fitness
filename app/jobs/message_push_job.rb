# 중복 발송이 될 수 있으므로 자동 재시도하지 않는다.
class MessagePushJob < ApplicationJob
  def perform(message, user_ids)
    client = FcmClient.new
    client.access_token
    content = message.message_content.content
    results = UserDevice.where(user_id: user_ids, enable: true).pluck(:token).uniq.map do |token|
      client.send_message(token: token, title: message.title, content: content)
    rescue MessageApi::Error
      false
    end
    success = results.count(true)
    record(message, success.positive? ? 1 : -1, success.positive? ? 'success' : 'push failed', success, results.size - success)
  rescue MessageApi::Error => e
    record(message, -1, e.message, 0, user_ids.size)
  end

  private

  def record(message, code, text, success, error)
    message.message_results.create!(result_code: code, result_message: text, msg_type: 'PUSH',
                                    success_cnt: success, error_cnt: error, test_mode: MessageApi.test_mode?)
  end
end
