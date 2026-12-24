# 출입통제 서버의 비밀번호(AccessController#password)를 암호화하는 키. secret_key_base 에서 만든다.
# secret_key_base 를 바꾸면 저장된 비밀번호를 읽을 수 없으므로 다시 등록해야 한다(rake access_control:add).
keys = %i[primary_key deterministic_key key_derivation_salt].index_with do |name|
  Rails.application.key_generator.generate_key("active_record_encryption/#{name}", 32).unpack1('H*')
end
Rails.application.config.active_record.encryption.merge!(keys)
# 다른 초기화 파일이 먼저 Active Record 를 불렀으면 위의 설정을 이미 읽어 간 뒤다.
ActiveRecord::Encryption.configure(**Rails.application.config.active_record.encryption)
