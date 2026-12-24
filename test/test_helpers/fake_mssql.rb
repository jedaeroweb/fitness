# MssqlClient 대신 쓰는 메모리 DB. 지점(host)마다 표가 따로 있다.
class FakeMssql
  attr_reader :tables

  def initialize = @tables = Hash.new { |all, name| all[name] = [] }

  def count(table, where) = matches(table, where).size
  def find(table, where) = matches(table, where).first&.transform_keys(&:to_s)
  def insert(table, values) = @tables[table] << values.dup
  def update(table, values, where) = matches(table, where).each { |row| row.merge!(values) }
  def delete(table, where) = @tables[table] -= matches(table, where)
  def transaction = yield

  private

  def matches(table, where) = @tables[table].select { |row| where.all? { |name, value| row[name] == value } }
end
