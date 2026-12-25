require 'test_helper'
require 'test_helpers/admin_setup'

class AdminBranchesTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('본점')
    @second = create_branch('2호점').tap { |branch| branch.update!(company: @branch.company) }
    @other = create_branch('남의지점')
    @me = create_admin(@branch, role: 'administrator')
    log_in @me
  end

  test 'only branches of the own company are listed, opened, changed and deleted' do
    %w[administrator super_administrator].each do |role|
      @me.admin.role_admin.update!(role: Role.find_or_create_by!(role: role) { |r| r.title = role })
      get admin_branches_path
      assert_equal %w[2호점 본점], css_select('#branches .setting-title').map(&:text)
      [admin_branch_path(@other), edit_admin_branch_path(@other)].each do |path|
        get path
        assert_response :not_found
      end
      patch admin_branch_path(@other), params: { branch: { title: '빼앗음' } }
      assert_response :not_found
      delete admin_branch_path(@other)
      assert_response :not_found
      assert_equal ['남의지점', true], [@other.reload.title, @other.enable]
    end
  end

  test 'a branch is made in and stays in the own company' do
    create_sales_masters
    assert_difference('Branch.count', 1) { post admin_branches_path, params: { branch: { title: '3호점', phone: '0211112222', company_id: @other.company_id } } }
    made = Branch.last
    assert_equal [@branch.company, Payment.where(id: [Payment::CASH, Payment::CARD]).order(:id).pluck(:title)], [made.company, made.branch_setting.payment_titles]
    follow_redirect!
    assert_select '#show-branch .info-list', /02-1111-2222.*#{Payment.find(Payment::CASH).title}, 카드결제/m
    delete destroy_user_session_path
    log_in create_admin(made, email: 'new@example.com')
    get admin_root_path
    assert_response :success
    delete destroy_user_session_path
    log_in @me
    patch admin_branch_path(@second), params: { branch: { title: '이름변경', company_id: @other.company_id, enable: '0' } }
    assert_equal ['이름변경', @branch.company_id, true], [@second.reload.title, @second.company_id, @second.enable]
  end

  test 'a deleted branch disappears but its records stay and its staff cannot log in' do
    staff = create_admin(@second, email: 'staff@example.com')
    login = staff.sessions.create!
    User.create!(branch: @second, name: '김회원')
    records = %w[Branch.count BranchSetting.count Admin.count User.count UserAdmin.count]
    assert_no_difference(records) { delete admin_branch_path(@second) }
    assert_redirected_to admin_branches_path
    follow_redirect!
    assert_select '.alert', /2호점 지점이 삭제되었습니다/
    assert_equal %w[본점], css_select('#branches .setting-title').map(&:text)
    assert_not Session.exists?(login.id)
    delete admin_branch_path(@second)
    assert_response :not_found

    delete destroy_user_session_path
    assert_no_difference('Session.count') { log_in staff }
    assert_equal I18n.t('auth.sessions.blocked.branch_deleted'), flash[:alert]
    log_in @me
    assert_redirected_to admin_root_path
  end

  test 'the own branch cannot be deleted' do
    get admin_branches_path
    assert_select "#branches a.btn-danger[href='#{admin_branch_path(@branch)}']", 0
    assert_select "#branches a.btn-danger[href='#{admin_branch_path(@second)}']", 1
    delete admin_branch_path(@branch)
    follow_redirect!
    assert_select '.alert', /자기가 속한 지점은 삭제할 수 없습니다/
    assert @branch.reload.enable
  end

  private

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end
end
