# Devise 시절의 비밀번호 해시는 "비밀번호 + pepper"로 만들어져 있다.
# 그런 해시로 로그인에 성공하면 pepper 없는 해시로 바꿔 저장한다.
# 모든 사용자의 해시가 바뀐 뒤에는 이 concern을 지워도 된다.
module LegacyPepperPassword
  extend ActiveSupport::Concern

  LEGACY_PEPPER = '6d138eac1aebdfca0b9c931a59f79ceec581e5d8ec39c9889c2e6140c78c3b7f7ebe0d40232374ea777453c321f0bc7b6130a9eb0e4c5c3900e3bb3992bdebb8'.freeze

  def authenticate_password(unencrypted_password)
    super || authenticate_legacy_password(unencrypted_password)
  end

  def authenticate(unencrypted_password)
    authenticate_password(unencrypted_password)
  end

  private

  def authenticate_legacy_password(unencrypted_password)
    return false if unencrypted_password.blank? || password_digest_was.blank?
    return false unless BCrypt::Password.new(password_digest_was).is_password?("#{unencrypted_password}#{LEGACY_PEPPER}")

    update_columns(password_digest: BCrypt::Password.create(unencrypted_password))
    self
  end
end
