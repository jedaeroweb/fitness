# MSSQL 에 접속해서 간단한 조회와 저장을 한다. 접속은 블록이 끝나면 닫는다.
# 표와 칸 이름은 코드에 적은 것만 쓰고, 값은 모두 quote 를 거친다.
class MssqlClient
  LOGIN_TIMEOUT = 5
  TIMEOUT = 15

  # PHP(sqlsrv)는 기본으로 켜져 있다. 끄면 칸보다 긴 값이 오류 없이 잘려서 들어간다.
  SETTINGS = 'SET ANSI_NULLS, ANSI_PADDING, ANSI_WARNINGS, ARITHABORT, CONCAT_NULL_YIELDS_NULL, QUOTED_IDENTIFIER, XACT_ABORT ON'.freeze

  # 접속하지 못했거나 쿼리가 실패했다.
  class Error < StandardError; end

  def self.open(host:, port:, database:, username:, password:)
    client = new(TinyTds::Client.new(host: host, port: port, database: database, username: username, password: password,
                                     login_timeout: LOGIN_TIMEOUT, timeout: TIMEOUT, appname: 'fitness', encoding: 'UTF-8'))
    client.setup
    yield client
  rescue TinyTds::Error => e
    raise Error, e.message
  ensure
    client&.close
  end

  def initialize(connection)
    @connection = connection
  end

  def setup = run(SETTINGS)

  def close
    @connection.close
  end

  def count(table, where)
    rows("SELECT COUNT(*) AS n FROM #{table} WHERE #{conditions(where)}").first['n']
  end

  def find(table, where)
    rows("SELECT TOP 1 * FROM #{table} WHERE #{conditions(where)}").first
  end

  def insert(table, values)
    run("INSERT INTO #{table} (#{values.keys.join(', ')}) VALUES (#{values.values.map { |value| quote(value) }.join(', ')})")
  end

  def update(table, values, where)
    run("UPDATE #{table} SET #{values.map { |name, value| "#{name} = #{quote(value)}" }.join(', ')} WHERE #{conditions(where)}")
  end

  def delete(table, where)
    run("DELETE FROM #{table} WHERE #{conditions(where)}")
  end

  def transaction
    run('BEGIN TRANSACTION')
    result = yield
    run('COMMIT TRANSACTION')
    result
  rescue StandardError
    # 접속이 끊겼으면 되돌리는 것도 실패하지만, 그때는 서버가 알아서 되돌린다.
    begin
      run('IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION')
    rescue TinyTds::Error
      nil
    end
    raise
  end

  # 한글이 깨지지 않게 글자는 N'...' 으로 쓴다.
  def quote(value)
    case value
    when nil then 'NULL'
    when Integer then value.to_s
    when String then "N'#{value.delete("\0").gsub("'", "''")}'"
    else raise ArgumentError, "MSSQL 에 쓸 수 없는 값: #{value.class}"
    end
  end

  private

  # 조건이 비면 표 전체를 바꾸게 되므로 막는다.
  def conditions(where)
    raise ArgumentError, '조건이 없습니다' if where.empty?

    where.map { |name, value| value.nil? ? "#{name} IS NULL" : "#{name} = #{quote(value)}" }.join(' AND ')
  end

  def rows(sql) = @connection.execute(sql).to_a

  def run(sql) = @connection.execute(sql).do
end
