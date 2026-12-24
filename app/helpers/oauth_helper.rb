module OauthHelper
  # 로그인 화면에 보일 SNS. 순서는 config/initializers/omniauth.rb 를 따른다.
  def oauth_providers_shown
    config = Rails.configuration.x
    Rails.env.development? ? config.oauth_keys.keys : config.oauth_providers
  end
end
