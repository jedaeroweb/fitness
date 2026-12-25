require 'test_helper'

class AdminMessagesTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  PASSWORD = 'a12345'.freeze

  setup do
    payment = Payment.find_or_create_by!(title: 'cash')
    @branch = Branch.create!(title: 'b1', company: Company.create!(title: 'c1'),
                             branch_setting_attributes: { use_unique_number: true, branch_setting_payments_attributes: [{ payment_id: payment.id }] })
    user = create_user('admin')
    admin = Admin.create!(branch: @branch, name: 'a')
    role = Role.find_or_create_by!(role: 'super_administrator') { |r| r.title = 'r' }
    RoleAdmin.create!(admin: admin, role: role)
    UserAdmin.create!(user: user, admin: admin)

    { 1 => 'SMS', 2 => 'Push' }.each { |id, title| MessageSendType.find_or_create_by!(id: id) { |t| t.title = title } }
    @sms = create_message('sms title', 1)
    @push = create_message('push title', 2, send_all: 1)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end

  test 'tabs filter by send type' do
    get admin_messages_path
    assert_response :success
    assert_select '#send_list tbody tr', 2

    get admin_messages_path(type: 'push')
    assert_select '#send_list tbody tr', 1
    assert_select '#send_list td a', text: 'push title'
    assert_select '#send_list td', text: I18n.t(:message_send_all)
    assert_select '.nav-pills a.active', text: I18n.t(:message_type_push)

    assert_select '#messages > a.btn-primary:last-child', '메세지 보내기'

    get admin_messages_path(type: 'push', list_type: 'module')
    assert_select '#message_tiles .tile-card', 1
    assert_select '.view-toggle a[href*="type=push"]', 2
    get admin_messages_path(type: 'unknown', list_type: 'list')
    assert_select '#send_list tbody tr', 2
  end

  test 'shows receivers and fee' do
    %w[u1 u2 u3 u4].each { |name| @sms.message_receivers.create!(user: create_user(name)) }
    @sms.message_results.create!(result_code: 1, result_message: 'ok', msg_id: 1, msg_type: 'SMS', success_cnt: 4)

    get admin_messages_path(type: 'sms')
    assert_select '#send_list td', text: "u1, u2, u3 #{I18n.t(:message_etc_users, count: 1)}"
    assert_select '#send_list td', text: "33.6#{I18n.t(:currency)}"
  end

  test 'deletes a message' do
    assert_difference('Message.count', -1) { delete admin_message_path(@sms) }
    assert_redirected_to admin_messages_path
  end

  test 'sends sms to selected users and records the result' do
    receivers = [create_user('01011112222'), create_user('01033334444')]
    @branch.update!(phone: '021234567', point: 100)
    requests = stub_api({ 'result_code' => 1, 'message' => 'success', 'msg_id' => '9', 'success_cnt' => 2, 'error_cnt' => 0, 'msg_type' => 'SMS' }) do
      post_message(user: receivers.map(&:id))
    end

    message = Message.last
    assert_redirected_to admin_message_path(message)
    assert_equal 1, requests.size
    assert_equal '01011112222,01033334444', requests[0][:receiver]
    assert_equal '021234567', requests[0][:sender]
    assert_equal 'N', requests[0][:testmode_yn]
    assert_equal receivers.map(&:id).sort, message.message_receivers.pluck(:user_id).sort
    assert_equal BigDecimal('83.2'), @branch.reload.point
    follow_redirect!
    assert_response :success
    assert_select '#message-notice'
  end

  test 'test mode does not charge points' do
    user = create_user('01011112222')
    @branch.update!(phone: '021234567')
    requests = stub_api({ 'result_code' => 1, 'message' => 'ok', 'success_cnt' => 1, 'error_cnt' => 0, 'msg_type' => 'SMS' }, test_mode: 'Y') { post_message(user: [user.id]) }
    assert_equal 'Y', requests[0][:testmode_yn]
    assert_equal 0, @branch.reload.point
    assert Message.last.message_results.first.test_mode?
  end

  test 'api failure is shown and not charged' do
    user = create_user('01011112222')
    @branch.update!(phone: '021234567', point: 100)
    stub_api({ 'result_code' => -101, 'message' => 'auth error' }) { post_message(user: [user.id]) }
    assert_match 'auth error', flash[:alert]
    assert_equal 100, @branch.reload.point
  end

  test 'nothing is sent when points, sender or receivers are missing' do
    user = create_user('01011112222')
    foreign = create_user('01055556666')
    foreign.update!(branch: Branch.create!(title: 'b2', company: @branch.company, branch_setting: @branch.branch_setting.dup.tap { |s| s.branch_setting_payments.build(payment_id: Payment.first.id) }))
    requests = stub_api({}) do
      assert_no_difference('Message.count') do
        post_message(user: [user.id])
        assert_response :unprocessable_entity
        assert_select '.alert-danger', /#{Regexp.escape(I18n.t(:message_branch_phone_empty))}/
        @branch.update!(phone: '021234567', point: 5)
        post_message(user: [user.id])
        assert_response :unprocessable_entity
        assert_select 'input[name="user[]"]', 1
        post_message(user: [foreign.id])
        assert_select '.alert-danger', /#{Regexp.escape(I18n.t(:message_no_receiver))}/
      end
    end
    assert_empty requests
  end

  test 'large sends are queued in chunks' do
    ids = Array.new(51) { |i| create_user(format('0101111%04d', i)).id }
    @branch.update!(phone: '021234567', point: 1000)
    stub_api({}) do
      assert_enqueued_jobs(2, only: MessageSmsJob) { post_message(user: ids) }
    end
    assert_match '51', flash[:notice]
  end

  test 'push or sms sends push to users with a device and sms to the rest' do
    MessageSendType.find_or_create_by!(id: 3) { |t| t.title = 'both' }
    with_device = create_user('01011112222')
    UserDevice.create!(user: with_device, token: 'tok')
    sms_only = create_user('01033334444')
    message = Message.new(branch: @branch, title: 't', message_send_type_id: 3, user_ids_to_send: [with_device.id, sms_only.id])
    assert_equal [with_device.id], message.send(:push_user_ids)
    assert_equal [sms_only.id], message.send(:sms_user_ids)

    key = OpenSSL::PKey::RSA.new(2048)
    Tempfile.create('fcm') do |file|
      file.write({ project_id: 'p', client_email: 'e', private_key: key.to_pem }.to_json)
      file.flush
      bodies = stub_api({ 'access_token' => 'a' }, env: { 'FCM_CREDENTIALS_FILE' => file.path }) do
        post_message(user: [with_device.id], type: 2)
      end
      assert_equal 'tok', JSON.parse(bodies.last)['message']['token']
    end
    assert_equal ['PUSH', 1, 0], Message.last.message_results.first.then { |r| [r.msg_type, r.success_cnt, r.fee] }
  end

  test 'image is converted to a small jpeg and sent as mms' do
    user = create_user('01011112222')
    @branch.update!(phone: '021234567', point: 100)
    response = { 'result_code' => 1, 'message' => 'success', 'success_cnt' => 1, 'error_cnt' => 0, 'msg_type' => 'MMS' }
    requests = stub_api(response) { post_message(user: [user.id], picture: png_upload) }

    fields = requests[0].to_h { |name, value, _| [name, value] }
    assert_equal 'MMS', fields['msg_type']
    assert_equal 'hi', fields['title']
    image = Magick::Image.from_blob(fields['image'].string).first
    assert_equal ['JPEG', 1000, 750], [image.format, image.columns, image.rows]
    assert_operator fields['image'].string.bytesize, :<=, MessagePictureUploader::MAX_BYTES
    assert_equal 40, @branch.reload.point
    get admin_message_path(Message.last)
    assert_select "img[src*='mms.jpg']"
  ensure
    Message.last&.message_picture&.destroy
  end

  test 'image is kept when validation fails and invalid files are rejected' do
    user = create_user('01011112222')
    @branch.update!(phone: '021234567', point: 100)
    requests = stub_api({}) do
      assert_no_difference('Message.count') do
        post_message(picture: png_upload)
        assert_response :unprocessable_entity
        assert_select 'input[name="message[message_picture_attributes][picture_cache]"][value$="mms.jpg"], input[name="message[message_picture_attributes][picture_cache]"][value$=".png"]', 1
        assert_select 'img[src^="data:image/jpeg"]', 1

        Tempfile.create(['bad', '.png']) do |file|
          file.write('not an image')
          file.flush
          post_message(user: [user.id], picture: Rack::Test::UploadedFile.new(file.path, 'image/png'))
        end
        assert_response :unprocessable_entity
      end
    end
    assert_empty requests
  end

  test 'messages and prepared messages of another branch stay hidden' do
    other = Branch.create!(title: 'b9', company: Company.create!(title: 'c9'), phone: '0299999999')
    message = Message.create!(branch: other, message_send_type_id: 1, title: 'x', message_content_attributes: { content: 'x' })
    prepared = PreparedMessage.create!(branch: other, title: 'x', prepared_message_content_attributes: { content: 'x' })
    [admin_message_path(message), admin_prepared_message_path(prepared), edit_admin_prepared_message_path(prepared), admin_prepared_message_content_path(prepared)].each do |path|
      get path
      assert_response :not_found, path
    end
  end

  test 'prepared messages can be created, changed and deleted' do
    post admin_prepared_messages_path, params: { prepared_message: { title: '', prepared_message_content_attributes: { content: '' } } }
    assert_response :unprocessable_entity
    assert_select '#error_explanation li', { minimum: 1 }
    post admin_prepared_messages_path, params: { prepared_message: { title: '만료 안내', prepared_message_content_attributes: { content: "<b>곧</b>\n만료" } } }
    prepared = PreparedMessage.last
    get admin_prepared_messages_path
    assert_select '#prepared_message_list td', /<b>곧<\/b>\s+만료/
    get admin_prepared_messages_path(list_type: 'module')
    assert_select '#prepared_message_tiles .tile-desc', /<b>곧<\/b>\s+만료/
    get admin_prepared_messages_path
    assert_select '#prepared_message_tiles', 1, '고른 모양을 기억한다'
    patch admin_prepared_message_path(prepared), params: { prepared_message: { title: '' } }
    assert_response :unprocessable_entity
    get admin_prepared_message_path(prepared)
    assert_select '.form-submit a[data-turbo-method=delete]', 1
    delete admin_prepared_message_path(prepared)
    assert_response :see_other
    assert_not PreparedMessage.exists?(prepared.id)
  end

  test 'prepared messages are switched on and off in the list and on the page' do
    prepared = PreparedMessage.create!(branch: @branch, title: '만료 안내', prepared_message_content_attributes: { content: '곧 만료' })
    switch = "##{ActionView::RecordIdentifier.dom_id(prepared, :enable)}"
    pages = [admin_prepared_messages_path(list_type: 'list'), admin_prepared_messages_path(list_type: 'module'), admin_prepared_message_path(prepared)]
    { '0' => '미사용', '1' => '사용' }.each do |value, label|
      patch toggle_enable_admin_prepared_message_path(prepared), params: { enable: value }, as: :turbo_stream
      assert_response :success
      assert_equal value == '1', prepared.reload.enable
      pages.each do |path|
        get path
        assert_select "#{switch} label", { text: label, count: 1 }, path
      end
      get admin_prepared_message_select_path(popup: true)
      assert_select 'tr[data-title="만료 안내"]', value.to_i
    end
    get admin_prepared_messages_path
    assert_select '#admin-header .section-tab', '준비된 메시지'

    other = Branch.create!(title: 'b9', company: Company.create!(title: 'c9'), phone: '0299999999')
    outside = PreparedMessage.create!(branch: other, title: 'x')
    patch toggle_enable_admin_prepared_message_path(outside), params: { enable: '0' }
    assert_response :not_found
    assert outside.reload.enable
  end

  test 'prepared message popup carries title and content' do
    PreparedMessage.create!(branch: @branch, title: 'pt', prepared_message_content_attributes: { content: %(a "b"\n<c>) })
    get admin_prepared_message_select_path(popup: true)
    assert_response :success
    row = css_select('tr[data-title]').first
    assert_equal ['pt', %(a "b"\n<c>)], [row['data-title'], row['data-content']]
  end

  test 'form and branch phone field render' do
    get new_admin_message_path(user_id: create_user('01011112222').id)
    assert_response :success
    assert_select 'input[name="user[]"]', 1
    get edit_admin_branch_path(@branch)
    assert_select 'input[name="branch[phone]"]', 1
  end

  private

  def post_message(type: 1, picture: nil, **params)
    message = { message_send_type_id: type, title: 'hi', send_all: 0, message_content_attributes: { content: 'body' } }
    message[:message_picture_attributes] = { picture: picture } if picture
    post admin_messages_path, params: { message: message }.merge(params)
  end

  def png_upload
    file = Tempfile.new(['photo', '.png'])
    Magick::Image.read('plasma:') { |options| options.size = '1600x1200' }.first.write("png:#{file.path}")
    Rack::Test::UploadedFile.new(file.path, 'image/png')
  end

  # 실제 API를 호출하지 않고 요청 내용을 돌려준다.
  def stub_api(body, test_mode: 'N', env: {})
    env = { 'ALIGO_USER_ID' => 'id', 'ALIGO_API_KEY' => 'key', 'MESSAGE_TEST_MODE' => test_mode }.merge(env)
    before = ENV.to_h.slice(*env.keys)
    original = MessageApi.method(:post)
    requests = []
    response = Net::HTTPOK.new('1.1', '200', 'OK')
    response.define_singleton_method(:body) { body.to_json }
    MessageApi.define_singleton_method(:post) { |_url, request_body, _headers = {}| requests << request_body; response }
    ENV.update(env)
    yield
    requests
  ensure
    MessageApi.define_singleton_method(:post, original)
    env.each_key { |k| ENV[k] = before[k] }
  end

  def create_user(name)
    User.create!(branch: @branch, name: name, email: "#{name}@example.com", phone: name, password: PASSWORD)
  end

  def create_message(title, type_id, **attributes)
    Message.create!(branch: @branch, title: title, message_send_type_id: type_id, message_content_attributes: { content: 'body' }, **attributes)
  end
end
