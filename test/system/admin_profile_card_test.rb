require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminProfileCardSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'shows who it is and uploads a photo for a member and an employee' do
    branch = create_branch('b1')
    user = create_admin(branch)
    member = User.create!(branch: branch, name: '제갈은비', phone: '01000001023', gender: false, birthday: Date.current.years_ago(31) + 1)
    UserGroup.create!(user: member, group: Group.create!(branch: branch, title: 'VIP'))
    fc = Admin.create!(branch: branch, name: '김도현', phone: '010-0000-2001', is_fc: true, is_trainer: true, role_admin_attributes: { role_id: Role.first.id })
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    { member => [admin_user_path(member), ['제갈은비', '여 · 30세', '010-0000-1023', 'VIP']],
      fc => [admin_employee_users_path(fc), ['김도현', '010-0000-2001', 'FC', '트레이너']] }.each do |person, (path, texts)|
      visit path
      within '.profile-card' do
        texts.each { |text| assert_text text }
        assert_selector "img[src*='no_photo.webp']"
        find('input[type=file]', visible: :all).set(Rails.root.join('db/seeds/pictures/user_23.jpg').to_s)
        assert_selector "img[src*='medium_thumb_user_23.jpg']"
        accept_confirm { click_button '사진 삭제' }
        assert_selector "img[src*='no_photo.webp']"
        assert_no_button '사진 삭제'
        find('input[type=file]', visible: :all).set(Rails.root.join('db/seeds/pictures/user_23.jpg').to_s)
        assert_button '사진 삭제'
        dismiss_confirm { click_button '사진 삭제' }
        assert_selector "img[src*='medium_thumb_user_23.jpg']"
        assert_empty evaluate_script(<<~JS), '카드 여백을 넘은 요소'
          (() => { const edge = document.querySelector('.profile-card').getBoundingClientRect().right - 10
                   return [...document.querySelectorAll('.profile-info *')].filter(e => e.getBoundingClientRect().right > edge).map(e => e.outerHTML.slice(0, 120)) })()
        JS
      end
      sleep 0.3 if ENV['SHOT_DIR'] # 버튼 색이 다 바뀐 뒤에 찍는다.
      # 올린 파일은 임시 폴더에 있어서 화면에는 안 나오므로 캡처할 때만 그림을 넣는다.
      execute_script("document.querySelector('#profile_photo').src = 'data:image/jpeg;base64,#{[File.binread(Rails.root.join('db/seeds/pictures/user_23.jpg'))].pack('m0')}'") if ENV['SHOT_DIR']
      shot "profile_#{person.model_name.element}"
      label, form_path = person == member ? ['회원 추가', new_admin_user_path] : ['직원 추가', new_admin_employee_path]
      within('.people-list-header') { assert_text(person == member ? '1명' : '2명') }
      click_link label
      assert_current_path form_path
      visit path
      # 테스트 환경에는 카메라가 없어서 알림이 뜬다.
      accept_alert { click_link '사진 찍기' }
      assert_selector '.modal.show', text: '사진 찍기'
    end
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
