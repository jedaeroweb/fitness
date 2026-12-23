# 이름이나 전화번호로 찾기 (회원, 직원)
module PersonSearch
  extend ActiveSupport::Concern

  class_methods do
    # LIKE 의 ESCAPE 는 '!' 로 한다. 역슬래시는 MySQL 에서 문법 오류가 난다.
    # 숫자만 적으면 전화번호도 찾는다. 전화번호는 010-1234 처럼 적어도, 저장된 값에 하이픈이 있어도 찾는다.
    def search_person(word)
      word = word.to_s.strip
      return all if word.empty?

      found = where("#{table_name}.name LIKE ? ESCAPE '!'", "%#{sanitize_sql_like(word, '!')}%")
      return found unless word.match?(/\A[\d\s-]*\d[\d\s-]*\z/)

      found.or(where("REPLACE(#{table_name}.phone, '-', '') LIKE ?", "%#{word.delete('^0-9')}%"))
    end
  end
end
