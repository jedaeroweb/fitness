require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminHomeMessagesSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'member messages open in a popup and can be deleted' do
    branch = create_branch('b1')
    member = User.create!(branch: branch, name: '김회원', phone: '01011112222')
    MessageSendType.find_or_create_by!(id: 1) { |t| t.title = 'SMS' }
    %w[휴관안내 재등록안내].each do |title|
      message = Message.create!(branch: branch, title: title, message_send_type_id: 1, message_content_attributes: { content: "#{title} 드립니다.\n감사합니다." })
      MessageReceiver.create!(message: message, user: member)
    end
    user = create_admin(branch)
    user.update!(phone: '01033334444')
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_home_messages_path(member)
    assert_selector '#user_message_list tbody tr', count: 2
    shot 'message_list'
    click_link '휴관안내'
    assert_selector '#myModal.show'
    sleep 0.4
    shot 'message_popup'
    within('#myModal') do
      assert_text '감사합니다.'
      find('.modal-footer button').click
    end
    assert_no_selector '#myModal.show'
    accept_confirm { within('#user_message_list tbody tr:first-child') { click_link '삭제' } }
    assert_selector '#user_message_list tbody tr', count: 1
    assert_no_text '재등록안내'
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
