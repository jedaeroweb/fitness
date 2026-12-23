require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminCounselEditLogsSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'period buttons fill the dates and a log can be opened and deleted' do
    branch = create_branch('b1')
    user = create_admin(branch)
    counsel = Counsel.create!(branch: branch, registered_date: Date.current, user_name: '박방문', user_phone: '01033334444',
                              counsel_content_attributes: { content: '회원권 가격 문의' })
    counsel.update_with_log({ complete: true, change_content: '상담 완료' }, editor: user.admin)

    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_counsel_edit_logs_path
    choose '일주일'
    assert_equal 7, Date.parse(find('#s_end_date').value) - Date.parse(find('#s_start_date').value)
    within('#search_counsel_edit_log_form') { find('[type=submit]').click }
    assert_current_path(/date_p=7/)
    assert_checked_field '일주일'
    assert_text '상담 완료'
    page.save_screenshot("#{ENV['LOG_SHOT']}/log_index.png") if ENV['LOG_SHOT']

    within('#counsel_edit_log_list') { click_link '1' }
    assert_selector '#counsel_edit_log_fields td', text: '처리완료'
    page.save_screenshot("#{ENV['LOG_SHOT']}/log_show.png") if ENV['LOG_SHOT']
    accept_confirm { within('#view-counsel-edit-log') { click_link '삭제' } }
    assert_text '해당 데이터가 없습니다.'
  end
end
