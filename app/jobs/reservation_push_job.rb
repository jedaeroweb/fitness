# 예약 등록, 시간 변경, 취소를 회원에게 푸시로 알린다. 보낸 내용은 메세지 목록에도 남는다.
# 중복 발송이 될 수 있으므로 자동 재시도하지 않는다.
class ReservationPushJob < ApplicationJob
  # event: created, changed, canceled
  def self.notify(reservation, event, admin)
    return false unless reservation.waiting? && reservation.start_time.future?
    return false unless UserDevice.exists?(user_id: reservation.user_id, enable: true)

    unless FcmClient.configured?
      Rails.logger.warn('ReservationPushJob: FCM_CREDENTIALS_FILE is not configured')
      return false
    end
    perform_later(reservation, event, reservation.start_time, admin, reservation.start_time_before_last_save)
    true
  end

  # previous: 바꾸기 전 시간. changed 에서만 쓴다.
  def perform(reservation, event, start_time, admin, previous = nil)
    # 직원이 보는 언어가 아니라 기본 언어로 보낸다.
    title, content = I18n.with_locale(I18n.default_locale) do
      kind = reservation.reservation_type.in?(Reservation::SESSION_TYPES) ? :lesson : :other
      times = { time: start_time, previous: (previous if event == 'changed') }.compact.transform_values { |time| I18n.l(time, format: :reservation_push) }
      [I18n.t("reservations.push.#{event}.#{kind}.title"), I18n.t("reservations.push.#{event}.#{kind}.content", **times)]
    end
    message = Message.new(branch_id: reservation.branch_id, message_send_type_id: Message::PUSH, title: title, message_content_attributes: { content: content })
    message.user_ids_to_send = [reservation.user_id]
    message.dispatch(admin) || Rails.logger.warn("ReservationPushJob: #{message.errors.full_messages.join(', ')}")
  end
end
