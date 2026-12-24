require 'test_helper'
require 'test_helpers/fake_mssql'

# IstUser.php 와 같은 값을 쓰는지 본다.
# 실제 MSSQL 로도 돌려 볼 수 있다. IST 표가 있는 빈 테스트용 DB 여야 한다(내용을 모두 지운다).
#   IST_TEST_HOST=127.0.0.1 IST_TEST_PORT=14333 IST_TEST_DATABASE=IST_A IST_TEST_USER=sa IST_TEST_PASSWORD=... bin/rails test test/services/ist_user_test.rb
class IstUserTest < ActiveSupport::TestCase
  Device = Struct.new(:send_ip, :dest_ip, :device_id)
  DEVICES = [Device.new('192.168.0.2', '192.168.0.100', '001'), Device.new('192.168.0.2', '192.168.0.101', '002')].freeze
  TABLES = [IstUser::PERSON, IstUser::CARDHOLDER, IstUser::CONTROL, IstUser::PACKET].freeze

  setup do
    travel_to Time.zone.local(2026, 12, 24, 12)
    @data = { user_id: 7, user_name: "김O'회원", card_no: '0012345678', transaction_date: Date.new(2026, 1, 2), start_date: Date.new(2026, 12, 1), end_date: Date.new(2027, 2, 28) }
  end

  test 'insert registers the person, three cards and tells every device' do
    with_ist do |ist, db|
      assert ist.insert(@data)
      person = db.find(IstUser::PERSON, PersonID: '7')
      assert_equal ["김O'회원", "김O'회원", '20260102', '20270228', 0, '', 'admin'],
                   person.values_at('PersonFirstName', 'PersonLastName', 'PersonRegistrationDate', 'PersonExpirationDate', 'CompanyID', 'PersonMemo', 'LastUpdateLoginID')
      cards = %w[1 2 3].map { |index| db.find(IstUser::CARDHOLDER, PersonID: '7', IDIndex: index).values_at('IDRF', 'IDRFUSE', 'IDAccessRightID1', 'IDStop', 'IDValidDateStart', 'IDValidDateEnd', 'IDValidDateEndEnable') }
      assert_equal [['0012345678', '1', '000', '0', '20261201', '20270228', '1'], *([['', '0', '', '1', '20261201', '20270228', '0']] * 2)], cards
      DEVICES.each do |device|
        assert_equal 'RSTART', db.find(IstUser::CONTROL, DestIPAddress: device.dest_ip, DeviceID: device.device_id)['CommCommand']
        assert_equal %w[IDR1 7 0012345678 SW], db.find(IstUser::PACKET, DestIPAddress: device.dest_ip).values_at('PacketCommand', 'PacketData1', 'PacketData2', 'PacketStatus')
      end
      assert_equal ['0012345678', '000'], ist.content(7).values_at('IDRF', 'IDAccessRightID1')
      assert_nil ist.content(8)
    end
  end

  test 'insert again changes the same person and resends the packet' do
    with_ist do |ist, db|
      ist.insert(@data)
      db.update(IstUser::PACKET, { PacketStatus: 'OK', PacketResult: 'DONE' }, PacketData1: '7')
      ist.insert(@data.merge(user_name: '박회원', card_no: '0099999999', end_date: Date.new(2027, 5, 31)))
      assert_equal [1, 3, 2, 2], [[IstUser::PERSON, :PersonID], [IstUser::CARDHOLDER, :PersonID], [IstUser::CONTROL, :CommCommand], [IstUser::PACKET, :PacketData1]].map { |table, key| db.count(table, key => key == :CommCommand ? 'RSTART' : '7') }
      assert_equal %w[박회원 0099999999 20270531], ist.content(7).values_at('PersonLastName', 'IDRF', 'IDValidDateEnd')
      assert_equal ['0099999999', 'SW', nil], db.find(IstUser::PACKET, PacketData1: '7').values_at('PacketData2', 'PacketStatus', 'PacketResult')
    end
  end

  test 'stop ends the period yesterday, also for someone not registered yet' do
    with_ist do |ist, db|
      ist.insert(@data)
      ist.stop(@data.except(:start_date, :end_date))
      ist.stop(@data.except(:start_date, :end_date).merge(user_id: 8))
      %w[7 8].each do |id|
        assert_equal '20261223', db.find(IstUser::PERSON, PersonID: id)['PersonExpirationDate']
        assert_equal %w[20261222 20261223], db.find(IstUser::CARDHOLDER, PersonID: id, IDIndex: '1').values_at('IDValidDateStart', 'IDValidDateEnd')
      end
    end
  end

  test 'update changes only the name and the card of a registered person' do
    with_ist do |ist, db|
      changed = @data.except(:start_date, :end_date).merge(user_name: '새이름', card_no: '0011111111')
      assert ist.update(changed)
      assert_not ist.exists?(7)
      ist.insert(@data)
      ist.update(changed)
      assert_equal %w[새이름 0011111111 20261201 20270228], ist.content(7).values_at('PersonLastName', 'IDRF', 'IDValidDateStart', 'IDValidDateEnd')
    end
  end

  test 'delete removes only that person' do
    with_ist do |ist, db|
      ist.insert(@data)
      ist.insert(@data.merge(user_id: 70))
      ist.delete(7)
      assert_equal [0, 0, 0], [db.count(IstUser::PERSON, PersonID: '7'), db.count(IstUser::CARDHOLDER, PersonID: '7'), db.count(IstUser::PACKET, PacketData1: '7')]
      assert ist.exists?(70)
    end
  end

  test 'values are quoted and an empty condition is refused' do
    client = MssqlClient.new(nil)
    assert_equal ["N'x''; DROP TABLE a--'", 'NULL', '3'], ["x'; DROP TABLE a--", nil, 3].map { |value| client.quote(value) }
    assert_raises(ArgumentError) { client.delete(IstUser::PERSON, {}) }
  end

  test 'a failed step is rolled back on the server' do
    skip 'IST_TEST_HOST 가 없다' unless ENV['IST_TEST_HOST']
    with_ist do |ist, db|
      assert_raises(MssqlClient::Error) { with_ist { |other, _| other.insert(@data.merge(card_no: '1' * 50)) } }
      assert_not ist.exists?(7)
      assert_equal 0, db.count(IstUser::CARDHOLDER, PersonID: '7')
    end
    assert_raises(MssqlClient::Error) { MssqlClient.open(host: ENV['IST_TEST_HOST'], port: 1, database: 'x', username: 'x', password: 'x') { flunk } }
  end

  private

  def with_ist
    return FakeMssql.new.then { |db| yield IstUser.new(db, devices: DEVICES), db } unless ENV['IST_TEST_HOST']

    MssqlClient.open(host: ENV['IST_TEST_HOST'], port: ENV.fetch('IST_TEST_PORT', 1433).to_i, database: ENV.fetch('IST_TEST_DATABASE'),
                     username: ENV.fetch('IST_TEST_USER'), password: ENV.fetch('IST_TEST_PASSWORD')) do |db|
      TABLES.each { |table| db.send(:run, "DELETE FROM #{table}") }
      yield IstUser.new(db, devices: DEVICES), db
    end
  end
end
