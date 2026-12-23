# SQLite 에서 만든 schema.rb 는 user_id 가 int 라서, MySQL 에 불러오면 bigint 인 users.id 와 형식이 달라 외래키에서 멈춘다.
# 다른 테이블처럼 외래키 없이 쓴다. 회원을 지울 때 로그인 기록은 모델(dependent: :destroy)이 지운다.
class RemoveForeignKeyFromSessions < ActiveRecord::Migration[8.1]
  def up
    remove_foreign_key :sessions, :users, if_exists: true
  end

  def down
    add_foreign_key :sessions, :users
  end
end
