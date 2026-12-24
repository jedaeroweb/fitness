# 키가 설정된 서비스만 켠다. 화면의 소셜 로그인 버튼도 이 목록을 따른다.
require Rails.root.join('lib/omniauth/strategies/kakao')

providers = {}
providers[:kakao]         = [ENV['KAKAO_KEY'], ENV['KAKAO_SECRET'].presence] if ENV['KAKAO_KEY'].present?
# 트위터와 깃허브는 우선 쓰지 않는다. 다시 쓰려면 아래 두 줄의 주석을 풀고 oauth_keys 에도 넣는다.
# providers[:github]        = [ENV['GITHUB_KEY'], ENV['GITHUB_SECRET']] if ENV['GITHUB_KEY'].present?
providers[:naver]         = [ENV['NAVER_KEY'], ENV['NAVER_SECRET']] if ENV['NAVER_KEY'].present?
providers[:facebook]      = [ENV['FACEBOOK_APP_ID'], ENV['FACEBOOK_APP_SECRET']] if ENV['FACEBOOK_APP_ID'].present?
providers[:google_oauth2] = [ENV['GOOGLE_CLIENT_ID'], ENV['GOOGLE_CLIENT_SECRET']] if ENV['GOOGLE_CLIENT_ID'].present?
# providers[:twitter]       = [ENV['TWITTER_KEY'], ENV['TWITTER_SECRET']] if ENV['TWITTER_KEY'].present?
if ENV['CLIENT_ID'].present?
  providers[:apple] = [ENV['CLIENT_ID'], '', {
    scope: 'email name',
    team_id: ENV['TEAM_ID'],
    key_id: ENV['KEY_ID'],
    pem: ENV['PRIVATE_KEY']
  }]
end

# 화면에 나오는 순서와, 켜는 데 필요한 키
Rails.application.config.x.oauth_keys = {
  kakao: 'KAKAO_KEY', naver: 'NAVER_KEY', google_oauth2: 'GOOGLE_CLIENT_ID', facebook: 'FACEBOOK_APP_ID',
  # twitter: 'TWITTER_KEY', github: 'GITHUB_KEY',
  apple: 'CLIENT_ID'
}.freeze
Rails.application.config.x.oauth_providers = Rails.application.config.x.oauth_keys.keys & providers.keys

# 콜백 주소: /users/auth/:provider/callback
OmniAuth.config.path_prefix = '/users/auth'
OmniAuth.config.allowed_request_methods = [:post]
OmniAuth.config.logger = Rails.logger
OmniAuth.config.on_failure = ->(env) { Users::OmniauthCallbacksController.action(:failure).call(env) }

# Apple은 콜백을 외부 사이트에서 POST로 보내므로, 세션 쿠키가 SameSite=None이어야 state를 확인할 수 있다.
OmniAuth.config.before_request_phase = lambda do |env|
  next unless env['omniauth.strategy']&.name.to_s == 'apple'

  env['rack.session.options'][:same_site] = :none
  env['rack.session.options'][:secure] = true
end

Rails.application.config.middleware.use OmniAuth::Builder do
  providers.each { |name, args| provider name, *args }
end
