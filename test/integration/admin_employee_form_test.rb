require 'test_helper'
require 'test_helpers/admin_setup'

class AdminEmployeeFormTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    @roles = Role::RANKS.index_with { |role| Role.find_or_create_by!(role: role) { |r| r.title = role } }
    @editor = create_admin(@branch, role: 'administrator')
    log_in @editor.email
  end

  test 'an employee is saved with role, duties, memo and a login that works' do
    get new_admin_employee_path
    assert_response :success
    assert_select '#new-admin .translation_missing', 0
    assert_equal Role::RANKS.drop(1).map { |r| @roles[r].id.to_s }.sort, css_select('#admin_role_id option').map { |o| o['value'] }.sort

    assert_difference(%w[Admin.count User.count UserAdmin.count RoleAdmin.count AdminContent.count], 1) { create_employee }
    admin = Admin.last
    assert_redirected_to admin_employee_path(admin)
    assert_equal ['김신입', true, true, 30.0, 'operator', '오전 근무', @branch.id],
                 [admin.name, admin.is_fc, admin.is_trainer, admin.commission_rate, admin.role.role, admin.admin_contents.first.content, admin.branch_id]
    follow_redirect!
    assert_select '.user_sub', text: /new@example.com/
    assert_select '.user_sub .translation_missing', 0
    log_in 'new@example.com', 'secret1'
    get admin_employee_path(admin)
    assert_response :success
  end

  test 'an employee without an email has no login account' do
    assert_no_difference('User.count') { create_employee(email: '', password: '') }
    admin = Admin.last
    assert_nil admin.user
    # 나중에 계정을 만들 수 있다.
    assert_difference('User.count', 1) { update_employee(admin, email: 'later@example.com', password: 'secret1') }
    assert_equal 'later@example.com', admin.reload.user.email
  end

  test 'invalid input saves nothing' do
    [{ name: '' }, { password: '' }, { password: 'abc' }, { email: '' }, { email: 'x' }, { email: @editor.email }, { role_id: '' }, { role_id: 0 },
     { registration_date: '' }, { commission_rate: 101 }].each do |bad|
      assert_no_difference(%w[Admin.count User.count RoleAdmin.count AdminContent.count], bad.inspect) { create_employee(**bad) }
      assert_response :unprocessable_entity
      assert_select '#error_explanation li', { minimum: 1 }, bad.inspect
      assert_select '#error_explanation li', { text: /translation missing/i, count: 0 }
    end
  end

  test 'editing keeps the password unless it is given and ends other logins when it changes' do
    create_employee
    admin = Admin.last
    session = admin.user.sessions.create!
    get edit_admin_employee_path(admin)
    assert_select "input[name='admin[email]'][value='new@example.com']"
    assert_select '#admin_memo_body:not([hidden]) textarea', text: '오전 근무'

    update_employee(admin, name: '개명', password: '', email: 'changed@example.com', role_id: @roles['reader'].id, is_fc: '0',
                           admin_contents_attributes: { '0' => { id: admin.admin_contents.first.id, content: '오후 근무' } })
    assert_redirected_to admin_employee_path(admin)
    admin = Admin.find(admin.id)
    assert_equal ['개명', 'changed@example.com', 'reader', false, ['오후 근무']], [admin.name, admin.user.email, admin.role.role, admin.is_fc, admin.admin_contents.map(&:content)]
    assert admin.user.authenticate('secret1')
    assert Session.exists?(session.id)

    update_employee(admin, password: 'secret2')
    assert Admin.find(admin.id).user.authenticate('secret2')
    assert_not Session.exists?(session.id)

    update_employee(admin, name: '실패', email: '')
    assert_response :unprocessable_entity
    assert_equal '개명', admin.reload.name
  end

  test 'nobody can give or touch a higher role, or change their own' do
    boss = Admin.create!(branch: @branch, name: '대표', role_admin_attributes: { role_id: @roles['super_administrator'].id })
    assert_no_difference('Admin.count') { create_employee(role_id: @roles['super_administrator'].id) }
    assert_response :unprocessable_entity
    get edit_admin_employee_path(boss)
    assert_response :forbidden
    update_employee(boss, name: 'x')
    assert_response :forbidden
    delete admin_employee_path(boss)
    assert_response :forbidden
    assert_equal '대표', boss.reload.name
    get admin_employee_path(boss)
    assert_select "a[href='#{edit_admin_employee_path(boss)}']", 0

    me = @editor.admin
    get edit_admin_employee_path(me)
    assert_select '#admin_role_id', 0
    update_employee(me, role_id: @roles['reader'].id)
    assert_response :unprocessable_entity
    update_employee(me, name: '본인', email: @editor.email)
    assert_redirected_to admin_employee_path(me)
    assert_equal 'administrator', Admin.find(me.id).role.role

    other_branch = Admin.create!(branch: create_branch('b2'), name: '타지점')
    update_employee(other_branch, name: 'x')
    assert_response :not_found
  end

  test 'the status is saved, ends the logins, and cannot be changed for oneself' do
    create_employee
    admin = Admin.last
    assert_equal 'H', admin.status
    session = admin.user.sessions.create!
    get edit_admin_employee_path(admin)
    assert_equal %w[H R L], css_select('#admin_status option').map { |o| o['value'] }
    update_employee(admin, status: 'X')
    assert_response :unprocessable_entity
    assert Session.exists?(session.id)
    update_employee(admin, status: 'L')
    assert_redirected_to admin_employee_path(admin)
    assert_equal 'L', admin.reload.status
    assert_not Session.exists?(session.id)
    follow_redirect!
    assert_select '.user_sub', text: /휴직/

    me = @editor.admin
    get edit_admin_employee_path(me)
    assert_select '#admin_status', 0
    update_employee(me, status: 'R')
    assert_response :unprocessable_entity
    assert_select '#error_explanation li', text: '재직상태 는 자기 것을 바꿀 수 없습니다'
    assert_equal 'H', me.reload.status
  end

  test 'a deleted employee leaves the list and cannot log in, but the records stay' do
    create_employee
    admin = Admin.last
    session = admin.user.sessions.create!
    get admin_employee_path(admin)
    assert_select "#employee_info_card .card-tools a[href='#{edit_admin_employee_path(admin)}']", 1
    assert_no_match '담당하는 회원', css_select('#employee_info_card .danger').first['data-turbo-confirm']
    member = User.create!(branch: @branch, name: '김회원', user_fc_attributes: { admin_id: admin.id }, user_trainer_attributes: { admin_id: admin.id })
    get admin_employee_path(admin)
    assert_match '회원이 1명', css_select('#employee_info_card .danger').first['data-turbo-confirm']
    delete admin_user_path(admin.user)
    assert admin.user.reload.enable

    assert_no_difference(%w[Admin.count UserAdmin.count RoleAdmin.count UserFc.count AdminContent.count]) { delete admin_employee_path(admin) }
    assert_redirected_to admin_employees_path
    follow_redirect!
    assert_select '.alert', /김신입 직원이 삭제되었습니다/
    assert_select '#employee-list a', { text: '김신입', count: 0 }
    assert_not Session.exists?(session.id)
    assert_equal [false, admin.id], [admin.reload.enable, member.reload.user_fc.admin_id]
    get admin_employee_path(admin)
    assert_response :not_found
    get admin_user_path(member)
    assert_response :success
    delete admin_user_path(admin.user)
    assert_not admin.user.reload.enable

    log_in 'new@example.com', 'secret1'
    assert_equal I18n.t('auth.sessions.blocked.deleted'), flash[:alert]
  end

  test 'nobody can delete themselves' do
    me = @editor.admin
    get admin_employee_path(me)
    assert_select '#employee_info_card .card-tools a', 1
    assert_select '#employee_info_card .danger', 0
    delete admin_employee_path(me)
    assert_redirected_to admin_employee_path(me)
    assert_equal I18n.t('employees.own_delete'), flash[:alert]
    assert me.reload.enable
  end

  test 'plain staff cannot create or change employees' do
    create_employee
    target = Admin.last
    staff = create_admin(@branch, email: 'staff@example.com', role: 'sub_operator')
    log_in staff.email
    get new_admin_employee_path
    assert_response :forbidden
    assert_no_difference('Admin.count') { create_employee(email: 'x@example.com') }
    assert_response :forbidden
    update_employee(target, password: 'hacked1')
    assert_response :forbidden
    assert target.reload.user.authenticate('secret1')
  end

  private

  def log_in(email, password = PASSWORD)
    delete destroy_user_session_path
    post user_session_path, params: { user: { email: email, password: password } }
  end

  def create_employee(**attributes)
    post admin_employees_path, params: { admin: {
      name: '김신입', phone: '010-0000-5001', birthday: '1999-01-02', gender: 'false', registration_date: '2026-12-01', role_id: @roles['operator'].id, is_fc: '1', is_trainer: '1',
      commission_rate: '30', email: 'new@example.com', password: 'secret1', admin_contents_attributes: { '0' => { content: '오전 근무' } }
    }.merge(attributes) }
  end

  def update_employee(admin, **attributes)
    patch admin_employee_path(admin), params: { admin: attributes }
  end
end
