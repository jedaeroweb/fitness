require 'test_helper'
require 'test_helpers/admin_setup'

# 직원 정보 카드에서 항목을 눌러 바로 고치기
class AdminEmployeeFieldTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    @roles = Role::RANKS.index_with { |role| Role.find_or_create_by!(role: role) { |r| r.title = "역할-#{role}" } }
    @editor = create_admin(@branch, role: 'administrator')
    @user = create_admin(@branch, email: 'staff@example.com', role: 'operator')
    @staff = @user.admin
    post user_session_path, params: { user: { email: @editor.email, password: PASSWORD } }
  end

  test 'every item of the card is changed in place' do
    get admin_employee_path(@staff)
    assert_response :success
    assert_equal %w[name phone unique_number birthday gender registration_date status role_id duties email].map { |key| "field_#{key}" }, css_select('#employee_info_card .info-list > div[id]').map { |item| item['id'] }
    assert_equal Role::RANKS.drop(1).size, css_select('#field_role_id .dropdown-item').size
    assert_select '#field_status .dropdown-item.danger, #field_role_id .dropdown-item.danger', 0
    assert_select '.translation_missing', 0

    { 'name' => ['김개명', '김개명'], 'phone' => ['01012345678', '010-1234-5678'], 'birthday' => ['1990-05-06', '1990년'], 'gender' => ['false', '여'],
      'registration_date' => ['2026-01-02', '2026년'], 'status' => ['L', '휴직'], 'role_id' => [@roles['reader'].id, '역할-reader'], 'duties' => ['both', 'FC, 트레이너'],
      'commission_rate' => ['12.5', '12.5%'], 'email' => ['changed@example.com', 'changed@example.com'] }.each do |key, (value, shown)|
      change key, value
      assert_response :success, key
      assert_match(/id="field_#{key}".*저장됨.*#{shown}/m, response.body, key)
    end
    staff = Admin.find(@staff.id)
    assert_equal ['김개명', '01012345678', Date.new(1990, 5, 6), false, Date.new(2026, 1, 2), 'L', 'reader', true, true, 12.5, 'changed@example.com'],
                 [staff.name, staff.phone, staff.birthday, staff.gender, staff.registration_date, staff.status, staff.role.role, staff.is_fc, staff.is_trainer, staff.commission_rate, staff.user.email]
    assert staff.user.authenticate(PASSWORD)

    %w[phone birthday gender duties].each { |key| change key, ''; assert_response :success, key }
    staff = Admin.find(@staff.id)
    assert_equal [nil, nil, nil, false, false], [staff.phone, staff.birthday, staff.gender, staff.is_fc, staff.is_trainer]
    patch field_admin_employee_path(@staff), params: { field: 'name', value: '박개명' }
    assert_redirected_to admin_employee_path(@staff)
  end

  test 'the tabs, the photo card and the list follow the change' do
    change 'duties', 'fc'
    assert_match(/target="employee_tabs".*#{Regexp.escape(admin_employee_users_path(@staff))}/m, response.body)
    assert_no_match 'field_commission_rate', response.body
    change 'duties', 'trainer'
    assert_match 'field_commission_rate', response.body
    session = @user.sessions.create!
    change 'status', 'R'
    assert_match(/target="list_status_admin_#{@staff.id}".*퇴사/m, response.body)
    assert_match 'target="person_profile"', response.body
    assert_not Session.exists?(session.id)
  end

  test 'wrong values are refused with the reason and nothing is changed' do
    @staff.update!(is_trainer: true)
    [['name', ''], ['name', '가' * 61], ['birthday', '2026-02-31'], ['registration_date', ''], ['status', ''], ['role_id', ''], ['commission_rate', '101'], ['commission_rate', 'x'],
     ['email', ''], ['email', 'bad'], ['email', @editor.email]].each do |key, value|
      change key, value
      assert_response :unprocessable_entity, "#{key} #{value}"
      assert_match 'inline-error', response.body
      assert_no_match(/employee_info_card|translation missing/i, response.body)
    end
    [['status', 'X'], ['role_id', 0], ['role_id', @roles['super_administrator'].id], ['duties', 'x']].each do |key, value|
      change key, value
      assert_response :not_found, "#{key} #{value}"
    end
    change 'enable', '0'
    assert_response :bad_request
    staff = Admin.find(@staff.id)
    assert_equal [@staff.name, nil, 'H', 'operator', 0.0, 'staff@example.com'], [staff.name, staff.birthday, staff.status, staff.role.role, staff.commission_rate, staff.user.email]
  end

  test 'an old employee without a role or an account can still be changed' do
    old = Admin.create!(branch: @branch, name: '옛직원')
    get admin_employee_path(old)
    assert_select "#employee_info_card a.inline-button[href^='#{edit_admin_employee_path(old)}']", '계정 없음edit'
    change 'name', '새이름', old
    assert_response :success
    assert_equal '새이름', old.reload.name
    change 'email', 'new@example.com', old
    assert_response :unprocessable_entity
    assert_nil old.reload.user
    change 'role_id', @roles['reader'].id, old
    assert_equal 'reader', Admin.find(old.id).role.role
  end

  test 'own role and status, higher roles, other branches and readers are refused' do
    me = @editor.admin
    get admin_employee_path(me)
    assert_select '#field_name .inline-button'
    assert_select '#field_status, #field_role_id', 0
    [['status', 'R'], ['role_id', @roles['reader'].id]].each do |key, value|
      change key, value, me
      assert_response :unprocessable_entity
    end
    assert_equal %w[H administrator], [Admin.find(me.id).status, Admin.find(me.id).role.role]

    boss = Admin.create!(branch: @branch, name: '대표', role_admin_attributes: { role_id: @roles['super_administrator'].id })
    get admin_employee_path(boss)
    assert_select '.inline-button', 0
    change 'name', 'x', boss
    assert_response :forbidden
    change 'name', 'x', Admin.create!(branch: create_branch('b2'), name: '타점')
    assert_response :not_found

    me.role_admin.update!(role: @roles['sub_operator'])
    get admin_employee_path(@staff)
    assert_select '.inline-button', 0
    change 'name', 'x'
    assert_response :forbidden
    assert_equal '대표', boss.reload.name
  end

  private

  def change(key, value, admin = @staff)
    patch field_admin_employee_path(admin), params: { field: key, value: value }, as: :turbo_stream
  end
end
