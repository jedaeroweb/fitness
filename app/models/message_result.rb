class MessageResult < ApplicationRecord
  # 건당 요금(원). 푸시는 무료
  FEES = { 'SMS' => BigDecimal('8.4'), 'LMS' => BigDecimal('25.9'), 'MMS' => BigDecimal('60') }.freeze

  belongs_to :message

  def fee
    return 0 if test_mode?

    FEES.fetch(msg_type.to_s.upcase, 0) * success_cnt
  end

  def success?
    result_code.positive? && error_cnt.zero?
  end
end
