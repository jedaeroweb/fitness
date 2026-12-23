require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminPhotoViewerSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'the photo of a member and an employee opens large and closes' do
    branch = create_branch('b1')
    user = create_admin(branch)
    file = -> { File.open(Rails.root.join('db/seeds/pictures/user_23.jpg')) }
    member = User.create!(branch: branch, name: '김회원')
    UserPicture.create!(user: member, picture: file.call)
    employee = Admin.create!(branch: branch, name: '이직원')
    AdminPicture.create!(admin: employee, picture: file.call)
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    { member => admin_user_path(member), employee => admin_employee_path(employee) }.each do |person, path|
      visit path
      # 올린 파일은 임시 폴더에 있어서 테스트 서버가 보내지 못하므로 그림을 직접 넣는다.
      execute_script("const a = document.querySelector('.profile-photo .photo-open'); a.href = a.firstElementChild.src = 'data:image/jpeg;base64,#{[file.call.binmode.read].pack('m0')}'")
      2.times do |round|
        find('.profile-photo .photo-open').click
        assert_selector ".pswp--open img.pswp__img[alt='#{person.name}']"
        assert_equal true, evaluate_script("(i => i.complete && i.naturalWidth > 0)(document.querySelector('.pswp__img:not(.pswp__img--placeholder)'))")
        sleep 0.5
        page.save_screenshot("#{ENV['SHOT_DIR']}/photo_#{person.model_name.element}.png") if ENV['SHOT_DIR']
        round.zero? ? find(".pswp__button--close[title='닫기']").click : send_keys(:escape)
        assert_no_selector '.pswp'
        assert_current_path path
      end
    end
    visit admin_employee_path(user.admin)
    assert_no_selector '.photo-open'
  end
end
