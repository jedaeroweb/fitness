# 회원 한 명의 출입 권한을 지점의 출입통제 서버에 맞춘다. 실행할 때의 자료로 맞추므로 여러 번 해도 된다.
class AccessControlJob < ApplicationJob
  # 수강, 주문을 저장하는 트랜잭션이 끝난 뒤에 넣는다.
  self.enqueue_after_transaction_commit = true

  discard_on ActiveJob::DeserializationError
  # 끝내 접속하지 못해도 매일 도는 rake access_control:sync 가 맞춘다.
  retry_on MssqlClient::Error, wait: :polynomially_longer, attempts: 5 do |job, error|
    Rails.logger.error("AccessControlJob: access_controller #{job.arguments.first.id}: #{error.message}")
  end

  def perform(controller, user)
    controller.sync(user) if controller.enable?
  end
end
