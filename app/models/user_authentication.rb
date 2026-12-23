# 소셜 로그인 계정과 사용자의 연결
class UserAuthentication < ApplicationRecord
  belongs_to :user
  belongs_to :authentication_provider

  validates :uid, presence: true, uniqueness: { scope: :authentication_provider_id, case_sensitive: true }

  def self.find_for(provider, uid)
    joins(:authentication_provider).find_by(authentication_providers: { name: provider }, uid: uid.to_s)
  end

  def self.link!(user, provider, uid)
    create!(user: user, uid: uid.to_s, authentication_provider: AuthenticationProvider.find_or_create_by!(name: provider))
  end
end
