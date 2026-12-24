require 'test_helper'

# 카카오 서버 대신 정해 둔 응답으로 로그인 전체를 돌려 본다.
class KakaoStrategyTest < ActiveSupport::TestCase
  test 'asks kakao for a code, then for a token and the profile' do
    account = { 'email' => 'a@example.com', 'is_email_valid' => true, 'is_email_verified' => true, 'profile' => { 'nickname' => '카카오' } }
    location, token_request, auth = sign_in(account)
    assert_equal ['https://kauth.kakao.com/oauth/authorize', 'KEY', 'code'], [location.to_s.split('?').first, *query(location).values_at('client_id', 'response_type')]
    assert_equal 'http://example.org/users/auth/kakao/callback', query(location)['redirect_uri']
    assert_equal ['KEY', 'SECRET', 'CODE', query(location)['redirect_uri'], 'authorization_code'],
                 token_request.values_at('client_id', 'client_secret', 'code', 'redirect_uri', 'grant_type')
    assert_equal ['kakao', '123', '카카오', 'a@example.com'], [auth.provider, auth.uid, auth.info.name, auth.info.email]
  end

  test 'an unverified or missing email is left out' do
    assert_nil sign_in({ 'email' => 'a@example.com', 'is_email_valid' => true, 'is_email_verified' => false }).last.info.email
    auth = sign_in(nil).last
    assert_equal ['123', nil], [auth.uid, auth.info.email]
  end

  private

  def query(uri) = Rack::Utils.parse_query(uri.query)

  def sign_in(account)
    token_request = auth = nil
    json = { 'Content-Type' => 'application/json' }
    stubs = Faraday::Adapter::Test::Stubs.new do |stub|
      stub.post('https://kauth.kakao.com/oauth/token') { |env| token_request = Rack::Utils.parse_query(env.body) and [200, json, { access_token: 'T', token_type: 'bearer' }.to_json] }
      stub.get('https://kapi.kakao.com/v2/user/me') { |env| env.request_headers['Authorization'] == 'Bearer T' ? [200, json, { id: 123, kakao_account: account }.compact.to_json] : [401, json, '{}'] }
    end
    build = proc { |faraday| faraday.request(:url_encoded) and faraday.adapter(:test, stubs) }
    app = ->(env) { (auth = env['omniauth.auth']) and [200, {}, []] }
    strategy = OmniAuth::Strategies::Kakao.new(app, 'KEY', 'SECRET', request_path: '/users/auth/kakao', callback_path: '/users/auth/kakao/callback')
    strategy.options.client_options[:connection_build] = build
    session = {}
    request = Rack::MockRequest.new(strategy)
    validation = OmniAuth.config.request_validation_phase
    OmniAuth.config.request_validation_phase = nil
    location = URI(request.post('/users/auth/kakao', 'rack.session' => session)['Location'])
    request.get("/users/auth/kakao/callback?code=CODE&state=#{query(location)['state']}", 'rack.session' => session)
    [location, token_request, auth]
  ensure
    OmniAuth.config.request_validation_phase = validation if validation
  end
end
