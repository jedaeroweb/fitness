module Admin::MessagesHelper
  # message_send_type_id => [이름, 아이콘]
  MESSAGE_TYPES = { Message::SMS => %w[sms sms], Message::PUSH => %w[push notifications], Message::PUSH_OR_SMS => %w[push_or_sms call_split] }.freeze

  # 받는 사람을 limit명까지 보여주고 나머지는 "외 n명"으로 줄인다.
  def message_receiver_names(message, limit = 3)
    return t(:message_send_all) if message.send_all.positive?

    names = (message.users + message.temp_users).map(&:name)
    text = names.first(limit).join(', ')
    text += " #{t(:message_etc_users, count: names.size - limit)}" if names.size > limit
    text
  end

  def message_type_name(type_id)
    t("admin_messages.types.#{MESSAGE_TYPES.fetch(type_id).first}")
  end

  def message_type_badge(message)
    icon = MESSAGE_TYPES.fetch(message.message_send_type_id).last
    tag.span(tag.i(icon, class: 'material-icons', 'aria-hidden': true) + tag.span(message_type_name(message.message_send_type_id)),
             class: "message-type type-#{message.message_send_type_id}", title: message_type_name(message.message_send_type_id))
  end

  # 성공, 실패한 수. 결과가 아직 없으면 "발송중"
  def message_result_badges(message)
    results = message.message_results
    return tag.span(t('admin_messages.waiting'), class: 'badge text-bg-secondary') if results.empty?

    success, error = results.sum(&:success_cnt), results.sum(&:error_cnt)
    badges = []
    badges << tag.span(t('admin_messages.success', count: success), class: 'badge text-bg-success') if success.positive?
    badges << tag.span(t('admin_messages.failure', count: error), class: 'badge text-bg-danger') if error.positive? || success.zero?
    badges << tag.span(t(:message_test_mode), class: 'badge text-bg-warning') if results.any?(&:test_mode?)
    safe_join(badges, ' ')
  end

  def message_fee(message)
    message.fee ? "#{number_with_precision(message.fee, precision: 1, delimiter: ',')}#{t(:currency)}" : '-'
  end
end
