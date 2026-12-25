require 'application_system_test_case'

class AdminMessageFormTest < ApplicationSystemTestCase
  setup do
    payment = Payment.find_or_create_by!(title: 'cash')
    @branch = Branch.create!(title: 'b1', company: Company.create!(title: 'c1'), phone: '021234567',
                             branch_setting_attributes: { use_unique_number: true, branch_setting_payments_attributes: [{ payment_id: payment.id }] })
    user = User.create!(branch: @branch, name: 'admin', email: 'admin@example.com', phone: '01011112222', password: 'a12345')
    admin = Admin.create!(branch: @branch, name: 'a')
    role = Role.find_or_create_by!(role: 'super_administrator') { |r| r.title = 'r' }
    RoleAdmin.create!(admin: admin, role: role)
    UserAdmin.create!(user: user, admin: admin)
    { 1 => 'SMS', 2 => 'Push' }.each { |id, title| MessageSendType.find_or_create_by!(id: id) { |t| t.title = title } }
    12.times { |i| PreparedMessage.create!(branch: @branch, title: "준비#{i}", prepared_message_content_attributes: { content: "내용#{i}\n둘째 줄" }) }

    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: 'a12345'
    find('[type=submit]').click
    assert_no_current_path new_user_session_path
    visit new_admin_message_path
  end

  test 'prepared message fills title and content' do
    open_popup
    within('#myModal') do
      find('tr', text: '준비3').click
      click_button I18n.t(:select)
    end
    assert_field 'message[title]', with: '준비3'
    assert_field 'message[message_content_attributes][content]', with: "내용3\n둘째 줄"
    assert_selector '[data-message-form-target=bytes]', text: '13'
    assert_selector '.message-bubble', text: "준비3\n내용3\n둘째 줄"
    assert_no_selector '#myModal.show'

    # 다음 페이지에서도 고를 수 있다.
    open_popup
    within('#myModal') do
      find('.sl_pagination a', text: '2', exact_text: true).click
      find('tr', text: '준비11').click
      click_button I18n.t(:select)
    end
    assert_field 'message[title]', with: '준비11'
  end

  test 'picks and removes receivers' do
    assert_selector '#select_user_layer .users_input:empty'
    open_popup :select_user
    within('#myModal') do
      find('tr', text: 'admin').click
      click_button I18n.t(:select), exact: true
    end
    assert_selector '.select_user', text: 'admin'
    assert_no_selector '#myModal' # 팝업이 다 닫힐 때까지 기다린다.
    find('.select_user button').click
    assert_selector '#select_user_layer .users_input:empty'
    find('.message-choice', text: I18n.t(:message_send_all)).click
    assert_no_selector '#user_select'
  end

  test 'attaching and removing an image switches between mms and sms' do
    kind = '[data-message-form-target=kind]'
    assert_selector kind, text: 'SMS'
    Tempfile.create(['photo', '.png']) do |file|
      Magick::Image.new(200, 100).write("png:#{file.path}")
      attach_file 'message[message_picture_attributes][picture]', file.path
      assert_selector kind, text: 'MMS'
      assert_selector 'img[data-message-form-target=preview]'
      assert_operator evaluate_async_script("const i=document.querySelector('[data-message-form-target=preview]'), d=arguments[0]; i.decode().then(()=>d(i.naturalWidth),()=>d(0))"), :>, 0
      page.save_screenshot(ENV['SHOT']) if ENV['SHOT']
      click_button I18n.t(:message_picture_remove)
      assert_selector kind, text: 'SMS'
      assert_no_selector 'img[data-message-form-target=preview]'
    end

    find('.message-choice', text: '푸시').click
    assert_no_field 'message[message_picture_attributes][picture]'
  end

  test 'lists switch between list and tiles and fit a phone' do
    users = %w[김회원 이회원].map.with_index { |name, i| User.create!(branch: @branch, name: name, phone: "0101234123#{i}") }
    { 1 => '만료 안내', 2 => '휴관 안내' }.each do |type, title|
      message = Message.create!(branch: @branch, title: title, message_send_type_id: type, message_content_attributes: { content: '이번 주 일요일은 쉽니다.' })
      users.each { |user| message.message_receivers.create!(user: user) }
      message.message_results.create!(result_code: 1, result_message: 'ok', msg_id: 1, msg_type: 'SMS', success_cnt: 2)
    end
    shot 'msg_new'
    { admin_messages_path => 2, admin_prepared_messages_path => 12 }.each_with_index do |(path, count), i|
      visit path
      assert_selector '.table tbody tr', count: count
      shot "msg_list#{i}"
      click_link '타일형'
      assert_selector '.tile-card', count: count
      shot "msg_tiles#{i}"
      first('.tile-title a').click
      assert_selector '.form-submit', text: '목록으로'
      shot "msg_show#{i}"
    end
    visit new_admin_prepared_message_path
    shot 'msg_prepared_new'
    current_window.resize_to(420, 900)
    [admin_messages_path(list_type: 'list'), admin_messages_path(list_type: 'module'), new_admin_message_path, admin_prepared_messages_path(list_type: 'list')].each_with_index do |path, i|
      visit path
      assert_equal true, evaluate_script('document.documentElement.scrollWidth <= window.innerWidth'), path
      shot "msg_mobile#{i}"
    end
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end

  # Bootstrap은 열리는 애니메이션 중에는 닫기를 무시하므로 끝날 때까지 기다린다.
  def open_popup(link = :insert_from_prepared_message)
    click_link I18n.t(link)
    assert_selector '#myModal.show'
    assert_equal true, evaluate_async_script("const d=arguments[0]; Promise.all(document.getElementById('myModal').getAnimations({subtree:true}).map(a=>a.finished)).then(()=>setTimeout(()=>d(true),100))")
  end
end
