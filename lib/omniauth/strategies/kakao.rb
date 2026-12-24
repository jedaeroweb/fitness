require 'omniauth-oauth2'

module OmniAuth
  module Strategies
    # 카카오 로그인. https://developers.kakao.com/docs/latest/ko/kakaologin/rest-api
    # 받을 정보(닉네임, 이메일)는 카카오 개발자 사이트의 동의항목에서 정한다.
    class Kakao < OmniAuth::Strategies::OAuth2
      option :name, 'kakao'
      option :client_options, {
        site: 'https://kauth.kakao.com',
        authorize_url: 'https://kauth.kakao.com/oauth/authorize',
        token_url: 'https://kauth.kakao.com/oauth/token',
        auth_scheme: :request_body
      }

      uid { raw_info['id'].to_s }

      info do
        { 'name' => account['name'].presence || account.dig('profile', 'nickname'), 'email' => email }
      end

      extra { { raw_info: raw_info } }

      private

      def raw_info
        @raw_info ||= access_token.get('https://kapi.kakao.com/v2/user/me').parsed
      end

      def account
        raw_info['kakao_account'] || {}
      end

      # 인증하지 않았거나 다른 계정으로 넘어간 이메일은 쓰지 않는다.
      def email
        account['email'] if account['is_email_valid'] && account['is_email_verified']
      end
    end
  end
end
