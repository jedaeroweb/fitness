require 'net/http'

# 문자(알리고), 푸시(FCM) 클라이언트의 공통 부분
module MessageApi
  class Error < StandardError; end

  NETWORK_ERRORS = [SocketError, SystemCallError, Timeout::Error, EOFError, OpenSSL::SSL::SSLError, Net::ProtocolError].freeze

  # 운영 환경이 아니면 실제로 발송하지 않는다. MESSAGE_TEST_MODE=Y/N 으로 바꿀 수 있다.
  def self.test_mode?
    ENV.fetch('MESSAGE_TEST_MODE') { Rails.env.production? ? 'N' : 'Y' } != 'N'
  end

  # request_body: Hash는 폼, Array는 multipart(파일 첨부), String은 그대로 보낸다.
  def self.post(url, request_body, headers = {})
    uri = URI(url)
    request = Net::HTTP::Post.new(uri, headers)
    case request_body
    when Hash then request.set_form_data(request_body)
    when Array then request.set_form(request_body, 'multipart/form-data')
    else request.body = request_body
    end
    Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 30) { |http| http.request(request) }
  rescue *NETWORK_ERRORS => e
    raise Error, "#{e.class}: #{e.message}"
  end
end
