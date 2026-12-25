require 'test_helper'
require 'test_helpers/admin_setup'
require 'test_helpers/fake_mssql'

# 회원과 수강이 바뀌면 그 지점의 출입통제 서버에만 반영된다.
class AccessControlTest < ActionDispatch::IntegrationTest
  include AdminSetup
  include ActiveJob::TestHelper

  setup do
    create_sales_masters
    @servers = Hash.new { |all, host| all[host] = FakeMssql.new }
    @down = []
    servers, down = @servers, @down
    @open = MssqlClient.method(:open)
    MssqlClient.define_singleton_method(:open) do |host:, **, &block|
      raise MssqlClient::Error, 'connection refused' if down.include?(host)

      block.call(servers[host])
    end
    @branch, @other = create_branch('b1'), create_branch('b2')
    @controller = create_controller(@branch, 'server-a')
    create_controller(@other, 'server-b')
    @member = create_member(@branch, '김회원', '0000000001')
    @stranger = create_member(@other, '이회원', '0000000002')
  end

  teardown { MssqlClient.define_singleton_method(:open, @open) }

  test 'an enrollment opens the door of its own branch only' do
    perform_enqueued_jobs { enroll(@member) }
    assert_equal ['0000000001', ymd(Date.current + 29)], card('server-a', @member).values_at('IDRF', 'IDValidDateEnd')
    assert_empty @servers['server-b'].tables[IstUser::PERSON]
    perform_enqueued_jobs { enroll(@stranger) }
    assert_equal '0000000002', card('server-b', @stranger)['IDRF']
    assert_nil card('server-a', @stranger)
    assert_not_nil @controller.reload.last_synced_at
  end

  test 'changes of the enrollment, the order, the name and the card are followed' do
    perform_enqueued_jobs do
      sale = enroll(@member)
      sale.update!(end_date: Date.current + 60)
      assert_equal ymd(Date.current + 60), valid_until
      @member.update!(name: '새이름')
      assert_equal '새이름', @servers['server-a'].find(IstUser::PERSON, PersonID: @member.id.to_s)['PersonLastName']
      @member.user_unique_number.update!(unique_number: '0000000009')
      assert_equal '0000000009', card('server-a', @member)['IDRF']
      sale.order.update!(enable: false)
      assert_equal ymd(Date.current - 1), valid_until
      sale.order.update!(enable: true)
      assert_equal ymd(Date.current + 60), valid_until
      @member.reload.user_unique_number.destroy!
      assert_equal ymd(Date.current - 1), valid_until
    end
  end

  test 'an enrollment ended by the staff closes the door' do
    perform_enqueued_jobs do
      sale = enroll(@member)
      assert_equal ymd(Date.current + 29), valid_until
      assert sale.finish(end_on: Date.current)
      assert_equal ymd(Date.current - 1), valid_until
    end
    @controller.sync_all
    assert_equal ymd(Date.current - 1), valid_until
  end

  test 'a paused member cannot enter until the pause is over' do
    perform_enqueued_jobs do
      sale = enroll(@member)
      UserStop.create!(user: @member, orders: [sale.order], stop_start_date: Date.current, stop_end_date: Date.current + 2)
      assert_equal ymd(Date.current - 1), valid_until
    end
    travel 3.days do
      perform_enqueued_jobs { UserStopDailyJob.new.perform }
      assert_equal ymd(Date.current + 29), valid_until
    end
  end

  test 'a deleted member, a future enrollment and PT sessions do not open the door' do
    perform_enqueued_jobs do
      enroll(@member)
      @member.soft_delete
      assert_equal ymd(Date.current - 1), valid_until
    end
    future = create_member(@branch, '박회원', '0000000003')
    perform_enqueued_jobs do
      enroll(future, start_date: Date.current + 1)
      assert_equal ymd(Date.current - 1), valid_until(future)
      enroll(future, period_type_id: Course::COUNT)
      assert_equal ymd(Date.current - 1), valid_until(future)
    end
    travel 1.day do
      @controller.sync_all
      assert_equal ymd(Date.current + 28), valid_until(future)
    end
  end

  test 'nothing is queued without a server, and a member without a card number is left alone' do
    @controller.update!(enable: false)
    assert_no_enqueued_jobs { enroll(@member) }
    @controller.update!(enable: true)
    perform_enqueued_jobs { enroll(create_member(@branch, '최회원', 'A-7')) }
    assert_empty @servers['server-a'].tables[IstUser::PERSON]
  end

  test 'a server that is down does not break the sale and is caught up later' do
    @down << 'server-a'
    enroll(@member)
    assert_enqueued_jobs(1) { assert_raises(MssqlClient::Error) { @controller.sync(@member) } && clear_enqueued_jobs && AccessControlJob.perform_now(@controller, @member) }
    assert_equal 'connection refused', @controller.reload.last_error
    @down.clear
    assert_equal 1, @controller.sync_all
    assert_nil @controller.reload.last_error
    assert_equal ymd(Date.current + 29), valid_until
  end

  test 'a number of a deleted member is moved to the new owner' do
    perform_enqueued_jobs do
      enroll(@member)
      @member.soft_delete
      heir = create_member(@branch, '새회원', '0000000001')
      enroll(heir)
      @controller.sync(@member)
      @controller.sync_all
      assert_nil card('server-a', @member)
      assert_equal ymd(Date.current + 29), valid_until(heir)
    end
  end

  test 'the password is stored encrypted and never shown' do
    stored = AccessController.connection.select_value("SELECT password FROM access_controllers WHERE id = #{@controller.id}")
    assert_not_includes stored, 'secret-pw'
    assert_equal 'secret-pw', AccessController.find(@controller.id).password
    assert_not_includes @controller.inspect, 'secret-pw'
  end

  private

  def create_controller(branch, host)
    AccessController.create!(branch: branch, host: host, username: 'ist', password: 'secret-pw').tap { |controller| controller.devices.create!(send_ip: '10.0.0.2', dest_ip: '10.0.0.100') }
  end

  def create_member(branch, name, card_no)
    User.create!(branch: branch, name: name, user_unique_number_attributes: { unique_number: card_no })
  end

  def enroll(user, start_date: Date.current, period_type_id: 1)
    course = Course.create!(period_type_id: period_type_id, product: Product.create!(branch: user.branch, title: '헬스', price: 10_000))
    sale = Enroll.new(user_id: user.id, course_id: course.id, quantity: 1, start_date: start_date, end_date: start_date + 29 - (start_date - Date.current).to_i, price: 10_000, payment_method: 'card', transaction_date: Date.current)
    assert sale.save_sale(user.branch_id), sale.errors.full_messages.join
    sale
  end

  def card(host, user) = @servers[host].find(IstUser::CARDHOLDER, PersonID: user.id.to_s, IDIndex: '1')
  def valid_until(user = @member) = card('server-a', user)['IDValidDateEnd']
  def ymd(date) = date.strftime('%Y%m%d')
end
