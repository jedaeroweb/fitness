require 'test_helper'
require 'test_helpers/admin_setup'

class AdminPicturesTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    FileUtils.rm_rf(Dir["#{CarrierWave.root}/uploads/*"])
    @branch = create_branch('b1')
    @member = User.create!(branch: @branch, name: '김회원')
    @photo = UserPicture.create!(user: @member, picture: file)
  end

  test 'deleting removes the record and its files, and puts the empty photo back' do
    log_in create_admin(@branch)
    employee = Admin.create!(branch: @branch, name: '이직원')
    photo = AdminPicture.create!(admin: employee, picture: file)
    assert_equal 8, files.size

    { admin_user_path(@member) => admin_user_picture_path(@photo), admin_employee_path(employee) => admin_admin_picture_path(photo) }.each do |page, path|
      get page
      assert_select ".profile-photo form[action='#{path}']", 1
      delete path, as: :turbo_stream
      assert_response :success
      assert_match 'no_photo.webp', response.body
      assert_no_match 'profile-photo-delete', response.body
      get page
      assert_select '.profile-photo form', 0
    end
    assert_empty UserPicture.all.to_a + AdminPicture.all.to_a
    assert_empty files

    delete admin_user_picture_path(UserPicture.create!(user: @member, picture: file))
    assert_redirected_to admin_user_path(@member)
  end

  test 'the sale screens do not offer deleting' do
    log_in create_admin(@branch)
    get new_admin_enroll_path(user_id: @member.id)
    assert_select '#profile_photo'
    assert_select '.profile-photo-delete', 0
  end

  test 'photos of other branches or higher roles are kept, and readers cannot delete' do
    log_in create_admin(@branch, role: 'operator')
    boss = Admin.create!(branch: @branch, name: '대표', role_admin_attributes: { role_id: Role.create!(title: '최고', role: 'super_administrator').id })
    boss_photo = AdminPicture.create!(admin: boss, picture: file)
    other_photo = UserPicture.create!(user: User.create!(branch: create_branch('b2'), name: '타지점'), picture: file)
    get admin_employee_path(boss)
    assert_select '.profile-photo-delete', 0
    delete admin_admin_picture_path(boss_photo)
    assert_response :forbidden
    delete admin_user_picture_path(other_photo)
    assert_response :not_found

    delete destroy_user_session_path
    log_in create_admin(@branch, email: 'reader@example.com', role: 'reader')
    get admin_user_path(@member)
    assert_select '.profile-photo-delete', 0
    delete admin_user_picture_path(@photo)
    assert_response :forbidden
    assert_equal 12, files.size
  end

  private

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end

  def file
    Rails.root.join('db/seeds/pictures/user_01.jpg').open
  end

  def files
    Dir["#{CarrierWave.root}/uploads/**/*.jpg"]
  end
end
