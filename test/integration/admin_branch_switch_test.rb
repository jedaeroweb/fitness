require 'test_helper'
require 'test_helpers/admin_setup'

class AdminBranchSwitchTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    [1, 2, 3].each { |id| ServiceLevel.create!(id: id, title: "level#{id}") }
    @branch = create_branch('본점')
    @company = @branch.company
    @second = create_branch('2호점').tap { |branch| branch.update!(company: @company) }
    @other = create_branch('남의지점')
    @company.update!(service_level_id: 2)
    @me = create_admin(@branch)
    User.create!(branch: @branch, name: '본점회원')
    User.create!(branch: @second, name: '이호회원')
    log_in @me
  end

  test 'a super administrator moves to another branch of the company and back' do
    get admin_root_path
    assert_equal @branch.id, session[:branch_id]
    assert_equal %w[본점 2호점], css_select('.branch-switch-menu .dropdown-item').map { |b| b.text.sub('check', '').strip }
    assert_match '본점회원', css_select('#user-list').text

    switch @second
    assert_redirected_to admin_root_path
    follow_redirect!
    assert_equal @second.id, session[:branch_id]
    assert_select '.alert', /2호점 지점으로 이동했습니다/
    assert_select '.branch-switch-toggle strong', '2호점'
    assert_match '이호회원', css_select('#user-list').text
    assert_no_match '본점회원', css_select('#user-list').text
    assert_equal @branch.id, @me.admin.reload.branch_id

    # 옮겨 간 지점에서도 모든 메뉴와 등록 화면이 열리고, 화면의 링크가 끊기지 않는다.
    paths = css_select('#main-menu .menu-list > li > a, #setting-menu a, #admin-info[href]').map { |a| a['href'] } +
            [new_admin_user_path, new_admin_employee_path, new_admin_counsel_path, new_admin_reservation_path, new_admin_enroll_path, new_admin_message_path]
    paths.each do |path|
      get path
      assert_response :success, path
      assert_equal @second.id, session[:branch_id]
    end
    post admin_users_path, params: { user: { name: '새회원' } }
    assert_equal @second, User.find_by!(name: '새회원').branch

    switch @branch
    get admin_root_path
    assert_equal @branch.id, session[:branch_id]
    assert_select 'a#admin-info', 1
  end

  test 'only super administrators of companies with level 2 or 3 can move' do
    { nil => false, 1 => false, 2 => true, 3 => true }.each do |level, allowed|
      @company.update!(service_level_id: level)
      assert_switch(allowed, "level #{level}")
    end
    Role::RANKS.drop(1).each do |role|
      @me.admin.role_admin.update!(role: Role.find_or_create_by!(role: role) { |r| r.title = role })
      assert_switch(false, role)
    end
  end

  test 'other companies and deleted branches are refused' do
    switch @other
    assert_response :not_found
    @second.soft_delete
    switch @second
    assert_response :not_found
    get admin_root_path
    assert_equal @branch.id, session[:branch_id]
    # 지점이 하나만 남으면 버튼도 없다.
    assert_select '.branch-switch', 0
  end

  test 'returns to the own branch when the right or the branch is gone' do
    [-> { @company.update!(service_level_id: 1) }, -> { @second.soft_delete }].each do |change|
      @company.update!(service_level_id: 2)
      switch @second
      assert_equal @second.id, session[:branch_id]
      change.call
      get admin_root_path
      assert_response :success
      assert_equal @branch.id, session[:branch_id]
    end
  end

  test 'signed out visitors are sent to the login' do
    delete destroy_user_session_path
    switch @second
    assert_redirected_to new_user_session_path
  end

  private

  def assert_switch(allowed, message)
    get admin_locker_rentals_path
    assert_select '.branch-switch', { count: allowed ? 1 : 0 }, message
    switch @second
    assert_response allowed ? :see_other : :not_found, message
    assert_equal (allowed ? @second : @branch).id, session[:branch_id], message
    switch @branch if allowed
  end

  def switch(branch)
    patch admin_branch_switch_path, params: { branch_id: branch.id }
  end

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end
end
