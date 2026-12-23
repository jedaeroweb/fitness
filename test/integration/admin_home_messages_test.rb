require 'test_helper'
require 'test_helpers/admin_setup'

class AdminHomeMessagesTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    @member = User.create!(branch: @branch, name: '김회원', phone: '01011112222')
    @other = User.create!(branch: @branch, name: '박회원', phone: '01033334444')
    MessageSendType.find_or_create_by!(id: 1) { |t| t.title = 'SMS' }
    log_in create_admin(@branch)
  end

  test 'shows only the messages of the member' do
    get admin_home_messages_path(@member)
    assert_select '#user_message_list, #user_messages .summary', 0
    assert_select "#new_message[href='#{new_admin_message_path(user_id: @member)}']"

    message = create_message('안내', [@member, @other], content: "<b>첫 줄</b>\n둘째 줄")
    create_message('남의것', [@other])
    get admin_home_messages_path(@member)
    assert_select '#user_message_list tbody tr', 1
    assert_select "#user_message_list a[href='#{admin_message_content_path(message)}'][data-action='click->modal#open']", text: '안내'
    assert_select '#user_message_list td', text: /<b>첫 줄<\/b> 둘째 줄/
    assert_select '.translation_missing', 0

    get admin_message_content_path(message, popup: true)
    assert_select '.modal-title', text: '안내'
    assert_select '.modal-body br', 1
    get new_admin_message_path(user_id: @member)
    assert_select "input[name='user[]'][value='#{@member.id}']"
  end

  test 'deleting hides it from this member only' do
    message = create_message('안내', [@member, @other])
    assert_no_difference(['Message.count', 'MessageReceiver.count']) do
      delete admin_message_receiver_path(message.message_receivers.find_by!(user: @member))
    end
    assert_redirected_to admin_home_messages_path(@member)
    follow_redirect!
    assert_select '#user_message_list', 0
    get admin_home_messages_path(@other)
    assert_select '#user_message_list tbody tr', 1
  end

  test 'pages separately from the member list, newest first' do
    12.times { |i| create_message("메세지#{i}", [@member]) }
    get admin_home_messages_path(@member)
    assert_select '#user_message_list tbody tr', 10
    assert_select '#user_messages .summary', text: '총 12개의 메세지가 있습니다'
    assert_select '#user_message_list tbody tr:first-child a', text: '메세지11'
    get admin_home_messages_path(@member, message_page: 2)
    assert_select '#user_message_list tbody tr', 2
    assert_select '#user-list tbody tr', 3
  end

  test 'other branches and readers are refused' do
    branch = create_branch('b2')
    foreign = User.create!(branch: branch, name: 'x')
    message = create_message('x', [foreign], branch: branch)
    get admin_message_content_path(message)
    assert_response :not_found
    delete admin_message_receiver_path(message.message_receivers.first)
    assert_response :not_found

    receiver = create_message('y', [@member]).message_receivers.first
    log_in create_admin(@branch, email: 'rd@example.com', role: 'reader')
    delete admin_message_receiver_path(receiver)
    assert_response :forbidden
    assert receiver.reload.enable
  end

  private

  def create_message(title, users, content: '내용', branch: @branch)
    Message.create!(branch: branch, title: title, message_send_type_id: 1, message_content_attributes: { content: content }).tap do |message|
      users.each { |user| MessageReceiver.create!(message: message, user: user) }
    end
  end

  def log_in(user)
    delete destroy_user_session_path
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end
end
