require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminMemosSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'memo popup adds, edits and deletes on the board' do
    branch = create_branch('b1')
    member = User.create!(branch: branch, name: '김회원', phone: '01011112222')
    user = create_admin(branch)
    user.update!(phone: '01033334444')
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_home_memos_path(member)
    shot 'memo_empty'
    click_link 'new_memo'
    in_modal do
      fill_in 'user_content_content', with: "오전에만 연락 가능\n무릎 부상 이력"
      shot 'memo_popup'
      click_button '저장'
    end
    assert_current_path admin_home_memos_path(member)
    assert_selector '#memo_list tbody tr', count: 1
    shot 'memo_list'
    assert evaluate_script("[...document.querySelectorAll('.user-info span.btn')].every(e => e.scrollWidth <= e.clientWidth)"), '프로필 글자가 잘린다'
    assert evaluate_script("document.querySelector('#user-list table').getBoundingClientRect().right <= document.querySelector('#user_memos').getBoundingClientRect().left"), '회원 목록이 메모와 겹친다'

    click_link '오전에만 연락 가능 무릎 부상 이력'
    in_modal { click_link '수정' }
    within('#myModal') do
      fill_in 'user_content_content', with: '고친 메모'
      click_button '저장'
    end
    click_link '고친 메모'
    in_modal { accept_confirm { click_button '삭제' } }
    assert_text '등록된 메모가 없습니다.'
    assert_no_selector '.modal-backdrop'
    assert_no_selector 'body.modal-open'
  end

  private

  def in_modal(&block)
    assert_selector '#myModal.show'
    sleep 0.4
    within('#myModal', &block)
  end

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
