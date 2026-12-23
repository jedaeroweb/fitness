# 알리고 문자 API (https://smartsms.aligo.in/admin/api/spec.html)
class AligoClient
  SEND_URL = 'https://apis.aligo.in/send/'.freeze
  SMS_MAX_BYTES = 90
  MAX_BYTES = 2000
  TITLE_MAX_BYTES = 44

  def self.configured?
    ENV['ALIGO_USER_ID'].present? && ENV['ALIGO_API_KEY'].present?
  end

  # 통신사 기준(EUC-KR)으로 한글은 2바이트
  def self.bytesize(text)
    text.to_s.each_char.sum { |char| char.ascii_only? ? 1 : 2 }
  end

  def self.message_type(text, picture: false)
    return 'MMS' if picture

    bytesize(text) > SMS_MAX_BYTES ? 'LMS' : 'SMS'
  end

  # receivers: [[전화번호, 이름], ...], image: JPEG 데이터(있으면 MMS)
  def send_message(sender:, receivers:, title:, content:, image: nil)
    type = self.class.message_type(content, picture: image.present?)
    params = {
      user_id: ENV['ALIGO_USER_ID'], key: ENV['ALIGO_API_KEY'],
      sender: sender,
      receiver: receivers.map(&:first).join(','),
      destination: receivers.map { |phone, name| "#{phone}|#{name.to_s.tr(',|', '  ')}" }.join(','),
      msg: content, msg_type: type,
      testmode_yn: MessageApi.test_mode? ? 'Y' : 'N'
    }
    params[:title] = truncate_title(title) unless type == 'SMS'

    body = MessageApi.post(SEND_URL, image ? multipart(params, image) : params).body
    JSON.parse(body.to_s.dup.force_encoding('UTF-8'))
  rescue JSON::ParserError
    raise MessageApi::Error, 'invalid response'
  end

  private

  def multipart(params, image)
    params.map { |key, value| [key.to_s, value.to_s] } <<
      ['image', StringIO.new(image), { filename: 'mms.jpg', content_type: 'image/jpeg' }]
  end

  def truncate_title(title)
    bytes = 0
    title.to_s.each_char.take_while { |char| (bytes += self.class.bytesize(char)) <= TITLE_MAX_BYTES }.join
  end
end
