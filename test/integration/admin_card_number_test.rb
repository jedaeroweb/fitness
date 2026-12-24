require 'test_helper'
require 'test_helpers/admin_setup'

# 고유번호(출입카드 번호): 중복 막기, 전화번호로 만들기, 직원 화면에 보이기
class AdminCardNumberTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    @me = create_admin(@branch)
    @prefix = format('%02d', @branch.id)
    post user_session_path, params: { user: { email: @me.email, password: PASSWORD } }
  end

  test 'a number in use is refused on the card, the new form and the edit form' do
    first, second = add('김회원', number: '0012345678'), add('이회원', number: 'A-7')
    patch field_admin_user_path(second), params: { field: 'unique_number', value: ' 0012345678 ' }, as: :turbo_stream
    assert_response :unprocessable_entity
    assert_match '고유번호 은(는) 이미 존재합니다.', response.body

    post admin_users_path, params: { user: { name: '박회원', user_unique_number_attributes: { unique_number: '0012345678' } } }
    assert_response :unprocessable_entity
    assert_select '#error_explanation li', /이미 존재합니다/
    assert_nil User.find_by(name: '박회원')

    patch admin_user_path(second), params: { user: { name: '이회원', user_unique_number_attributes: { unique_number: '0012345678' } } }
    assert_response :unprocessable_entity
    assert_equal 'A-7', number(second), '저장에 실패해도 전의 번호가 남아야 한다'

    patch admin_user_path(first), params: { user: { name: '김개명', user_unique_number_attributes: { unique_number: '0012345678' } } }
    assert_redirected_to admin_user_path(first)
    assert_equal ['0012345678', 1], [number(first), UserUniqueNumber.where(user: first).count]
  end

  test 'another branch and deleted members do not take a number' do
    User.create!(branch: create_branch('b2'), name: '타점', user_unique_number_attributes: { unique_number: '0012345678' })
    first = add('김회원', number: '0012345678')
    first.soft_delete
    assert_equal '0012345678', number(add('이회원', number: '0012345678'))
  end

  test 'a number is made from the phone only when there is none' do
    assert_equal "#{@prefix}12345678".last(10), number(add('김회원', phone: '010-1234-5678'))
    assert_equal 'A-7', number(add('이회원', phone: '010-2222-3333', number: 'A-7'))
    clash = number(add('박회원', phone: '011-1234-5678'))
    assert_match(/\A#{@prefix}\d{8}\z/, clash)
    assert_not_equal "#{@prefix}12345678", clash

    member = add('최회원')
    assert_nil number(member)
    patch field_admin_user_path(member), params: { field: 'phone', value: '01044445555' }, as: :turbo_stream
    assert_match(/target="field_unique_number".*#{@prefix}44445555/m, response.body)
    patch field_admin_user_path(member), params: { field: 'phone', value: '01066667777' }, as: :turbo_stream
    assert_equal "#{@prefix}44445555", number(member), '이미 나눠 준 카드의 번호는 바뀌지 않는다'
    patch field_admin_user_path(member), params: { field: 'unique_number', value: '' }, as: :turbo_stream
    patch field_admin_user_path(member), params: { field: 'name', value: '최개명' }, as: :turbo_stream
    assert_nil number(member), '일부러 지운 번호는 다시 생기지 않는다'

    @branch.branch_setting.update!(use_unique_number: false)
    assert_nil number(add('정회원', phone: '01088889999'))
  end

  test 'long branch numbers still make ten digits' do
    assert_equal ['1231234567', '0112345678', '0100000012', nil], [[123, '01081234567'], [1, '010-1234-5678'], [1, '12'], [1, '']].map { |id, phone| UserUniqueNumber.generate(id, phone) }
  end

  test 'employees show a number made from their phone' do
    post admin_employees_path, params: { admin: { name: '박직원', phone: '010-7777-8888', email: 'staff@example.com', password: PASSWORD, registration_date: '2026-01-02', status: 'H', commission_rate: 0,
                                                  role_id: Role.find_or_create_by!(role: 'operator') { |r| r.title = 'o' }.id } }
    staff = Admin.find_by!(name: '박직원')
    get admin_employee_path(staff)
    assert_select '#employee_info_card dt', '고유번호'
    assert_select '#field_unique_number .inline-button span', "#{@prefix}77778888"

    get admin_employee_path(@me.admin)
    assert_nil number(@me)
    patch field_admin_employee_path(@me.admin), params: { field: 'phone', value: '01012121212' }, as: :turbo_stream
    assert_match "#{@prefix}12121212", response.body

    get admin_employee_path(Admin.create!(branch: @branch, name: '계정없음', phone: '01000001111'))
    assert_response :success
    @branch.branch_setting.update!(use_unique_number: false)
    get admin_employee_path(staff)
    assert_select '#employee_info_card dt', text: '고유번호', count: 0
  end

  test 'the number of an employee is changed on the card like that of a member' do
    add('김회원', number: '0012345678')
    staff = create_admin(@branch, email: 'staff@example.com', role: 'operator').admin
    change = ->(value, admin = staff) { patch field_admin_employee_path(admin), params: { field: 'unique_number', value: value }, as: :turbo_stream }

    change.call(' 0099999999 ')
    assert_response :success
    assert_match(/id="field_unique_number".*저장됨.*0099999999/m, response.body)
    ['0012345678', 'x' * 61].each do |value|
      change.call(value)
      assert_response :unprocessable_entity
      assert_match 'inline-error', response.body
      assert_equal '0099999999', number(staff.user)
    end
    change.call('')
    assert_response :success
    assert_nil number(staff.user)
    change.call('0012345678')
    assert_response :unprocessable_entity
    assert_nil number(staff.user)

    old = Admin.create!(branch: @branch, name: '계정없음')
    get admin_employee_path(old)
    assert_select '#field_unique_number', 0
    change.call('0011111111', old)
    assert_response :not_found
  end

  test 'the number of an employee is changed on the form' do
    add('김회원', number: '0012345678')
    staff = create_admin(@branch, email: 'staff@example.com', role: 'operator').admin
    base = { name: '직원', email: 'staff@example.com', registration_date: '2026-01-02', status: 'H', commission_rate: 0, role_id: staff.role.id }
    save = ->(more) { patch admin_employee_path(staff), params: { admin: base.merge(more) } }

    save.call(unique_number: '0099999999', phone: '01012121212')
    assert_redirected_to admin_employee_path(staff)
    get edit_admin_employee_path(staff)
    assert_select "input[name='admin[unique_number]'][value='0099999999']"

    save.call(unique_number: '0012345678', name: '바뀜')
    assert_response :unprocessable_entity
    assert_select '#error_explanation li', { text: '고유번호 은(는) 이미 존재합니다.', count: 1 }
    assert_select '#error_explanation li', 1
    assert_select "input[name='admin[unique_number]'][value='0012345678']"
    assert_equal ['0099999999', '직원'], [number(staff.user), staff.reload.name]

    save.call(unique_number: '')
    assert_equal '0099999999', number(staff.user), '회원 폼처럼 비워 두면 그대로다'

    post admin_employees_path, params: { admin: base.merge(name: '새직원', email: 'new@example.com', password: PASSWORD, phone: '01077778888', unique_number: 'B-1') }
    assert_equal 'B-1', number(Admin.find_by!(name: '새직원').user)
    post admin_employees_path, params: { admin: base.merge(name: '무계정', email: '', unique_number: 'B-2') }
    assert_response :unprocessable_entity
    assert_select '#error_explanation li', /로그인 계정이 있어야/
    assert_nil Admin.find_by(name: '무계정')
  end

  private

  def add(name, phone: nil, number: '')
    post admin_users_path, params: { user: { name: name, phone: phone, user_unique_number_attributes: { unique_number: number } } }
    User.find_by!(name: name)
  end

  def number(user) = UserUniqueNumber.find_by(user_id: user.id)&.unique_number
end
