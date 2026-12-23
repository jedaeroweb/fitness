# Firebase Cloud Messaging HTTP v1
class FcmClient
  TOKEN_URL = 'https://oauth2.googleapis.com/token'.freeze
  SCOPE = 'https://www.googleapis.com/auth/firebase.messaging'.freeze

  def self.configured?
    ENV['FCM_CREDENTIALS_FILE'].present? && File.file?(ENV['FCM_CREDENTIALS_FILE'])
  end

  # 성공하면 true
  def send_message(token:, title:, content:)
    response = MessageApi.post(
      "https://fcm.googleapis.com/v1/projects/#{credentials['project_id']}/messages:send",
      { validate_only: MessageApi.test_mode?, message: { token: token, notification: { title: title, body: content } } }.to_json,
      'Authorization' => "Bearer #{access_token}", 'Content-Type' => 'application/json'
    )
    Rails.logger.warn("FCM #{response.code}") unless response.is_a?(Net::HTTPSuccess)
    response.is_a?(Net::HTTPSuccess)
  end

  def access_token
    @access_token ||= begin
      response = MessageApi.post(TOKEN_URL, { grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: assertion })
      JSON.parse(response.body)['access_token'].presence || raise(MessageApi::Error, 'FCM access token error')
    end
  rescue JSON::ParserError, OpenSSL::PKey::PKeyError, SystemCallError => e
    raise MessageApi::Error, "FCM access token error (#{e.class})"
  end

  private

  def credentials
    @credentials ||= JSON.parse(File.read(ENV['FCM_CREDENTIALS_FILE']))
  end

  def assertion
    now = Time.now.to_i
    claims = { iss: credentials['client_email'], scope: SCOPE, aud: TOKEN_URL, iat: now, exp: now + 3600 }
    unsigned = [{ alg: 'RS256', typ: 'JWT' }, claims].map { |part| Base64.urlsafe_encode64(part.to_json, padding: false) }.join('.')
    signature = OpenSSL::PKey::RSA.new(credentials['private_key']).sign('SHA256', unsigned)
    "#{unsigned}.#{Base64.urlsafe_encode64(signature, padding: false)}"
  end
end
