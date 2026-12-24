require 'test_helper'
require 'test_helpers/admin_setup'

class AdminUserFieldTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    @me = create_admin(@branch)
    @member = User.create!(branch: @branch, name: '김회원')
    @fc, @fc2 = %w[상담일 상담이].map { |name| Admin.create!(branch: @branch, name: name, is_fc: true) }
    @trainer = Admin.create!(branch: @branch, name: '강사일', is_trainer: true, status: 'L')
    post user_session_path, params: { user: { email: @me.email, password: PASSWORD } }
  end

  test 'the person in charge is chosen, changed and removed on the member page' do
    get admin_user_path(@member)
    assert_select '#field_fc .inline-button.empty', /담당FC 선택/
    assert_equal %w[상담이 상담일], css_select('#field_fc .dropdown-item span').map(&:text)
    assert_select '#field_trainer .dropdown-item', /강사일 \(휴직\)/

    [[@fc, '상담일'], [@fc2, '상담이'], [@fc2, '상담이']].each do |admin, name|
      charge 'fc', admin.id
      assert_response :success
      assert_match(/target="field_fc".*<span>#{name}<\/span>.*담당FC 해제/m, response.body)
      assert_equal [admin.id], UserFc.where(user: @member).pluck(:admin_id)
    end
    charge 'trainer', @trainer.id
    assert_equal @trainer, @member.reload.user_trainer.admin
    charge 'fc', ''
    assert_match '해제됨', response.body
    assert_equal [nil, @trainer], [@member.reload.user_fc, @member.user_trainer.admin]
    charge 'fc', ''
    assert_response :success

    patch field_admin_user_path(@member), params: { field: 'fc', value: @fc.id }
    assert_redirected_to admin_user_path(@member)
  end

  test 'only suitable employees and members of the own branch are accepted' do
    other = create_branch('b2')
    outsider = Admin.create!(branch: other, name: '타점', is_fc: true)
    gone = Admin.create!(branch: @branch, name: '삭제', is_fc: true, enable: false)
    [@trainer, outsider, gone].each do |admin|
      charge 'fc', admin.id
      assert_response :not_found
    end
    charge 'enable', '0'
    assert_response :bad_request
    patch field_admin_user_path(User.create!(branch: other, name: '남')), params: { field: 'fc', value: @fc.id }
    assert_response :not_found
    assert_equal 0, UserFc.count
  end

  test 'every other item of the card is changed and cleared in place' do
    route = VisitRoute.create!(title: '간판')
    job = Job.create!(title: '학생')
    { 'name' => ['박회원', '박회원'], 'phone' => ['01012345678', '010-1234-5678'], 'birthday' => ['1990-05-06', '1990년'], 'registration_date' => ['2026-01-02', '2026년'],
      'unique_number' => ['A-7', 'A-7'], 'visit_route' => [route.id, '간판'], 'job' => [job.id, '학생'], 'company' => ['제대로', '제대로'] }.each do |key, (value, shown)|
      charge key, value
      assert_response :success, key
      assert_match(/target="field_#{key}".*#{shown}/m, response.body)
    end
    get admin_user_path(@member)
    assert_select '#user_additional_info .inline-button', 3
    assert_select '.info-list > #user_additional_info + #field_registration_date', 1
    @member.reload
    assert_equal ['박회원', '01012345678', Date.new(1990, 5, 6), Date.new(2026, 1, 2), 'A-7'], [@member.name, @member.phone, @member.birthday, @member.registration_date, @member.user_unique_number.unique_number]
    assert_equal [route, job, '제대로', 1, 1], [@member.user_additional.visit_route, @member.user_additional.job, @member.user_additional.company, route.reload.user_additionals_count, job.reload.user_additionals_count]

    %w[phone birthday unique_number visit_route company job].each { |key| charge key, ''; assert_response :success, key }
    @member.reload
    assert_equal [nil, nil, nil, nil, 0, 0], [@member.phone, @member.birthday, @member.user_unique_number, @member.user_additional, route.reload.user_additionals_count, job.reload.user_additionals_count]
    charge 'job', ''
    assert_nil @member.reload.user_additional
  end

  test 'the gender is chosen on the card and on the form, and can be left empty' do
    get admin_user_path(@member)
    # 자기 칸을 쓰지 않고 이름 옆에 붙는다.
    assert_equal %w[field_name field_gender], css_select('#user_info_card .name-fields > div').map { |item| item['id'] }
    assert_select '#user_info_card .info-list > #field_gender', 0
    assert_equal %w[남 여], css_select('#field_gender .dropdown-item span').map(&:text)
    assert_select '#field_gender .inline-button.empty', /성별 선택/
    assert_select '.gender-icon', 2
    %w[male female].each { |name| assert_select "#field_gender .dropdown-item svg.#{name}", 1 }
    { 'false' => [false, '여'], 'true' => [true, '남'] }.each do |value, (saved, shown)|
      charge 'gender', value
      assert_response :success
      assert_match(/target="field_gender".*<span>#{shown}<\/span>/m, response.body)
      assert_match(/target="user_profile_info".*#{shown}/m, response.body)
      assert_equal saved, @member.reload.gender
      get admin_user_path(@member)
      ['#field_gender_button', '#user_profile_info'].each { |place| assert_select "#{place} svg.gender-icon.#{saved ? 'male' : 'female'}", 1 }
    end
    charge 'gender', 'x'
    assert_response :not_found
    get edit_admin_user_path(@member)
    assert_select 'label[for=user_gender]', '성별'
    assert_select '#user_gender option[selected]', '남'
    charge 'gender', ''
    assert_nil @member.reload.gender

    { 'false' => false, '' => nil }.each do |value, saved|
      patch admin_user_path(@member), params: { user: { name: '김회원', gender: value } }
      assert_equal [saved], [@member.reload.gender]
    end
    post admin_users_path, params: { user: { name: '새회원', gender: 'true' } }
    assert User.find_by!(name: '새회원').gender
  end

  test 'wrong values are refused with the reason and nothing is changed' do
    User.create!(branch: @branch, name: '남', phone: '01099998888')
    @member.update!(phone: '01011112222')
    number = @member.user_unique_number.unique_number # 전화번호로 만든 번호
    [['name', ''], ['name', '가' * 61], ['phone', '01099998888'], ['phone', '1' * 21], ['birthday', '2026-02-31'], ['registration_date', ''], ['company', 'x' * 61], ['unique_number', 'x' * 61]].each do |key, value|
      charge key, value
      assert_response :unprocessable_entity, key
      assert_match 'inline-error', response.body
      assert_no_match 'user_profile_info', response.body
    end
    @member.reload
    assert_equal ['김회원', '01011112222', nil, nil, number], [@member.name, @member.phone, @member.birthday, @member.user_additional, @member.user_unique_number.unique_number]
    charge 'job', 0
    assert_response :not_found
  end

  test 'a member without a phone does not clash with another one' do
    2.times { |i| post admin_users_path, params: { user: { name: "무번호#{i}", phone: '' } } }
    assert_equal [nil, nil], User.where('name LIKE ?', '무번호%').pluck(:phone)
  end

  test 'readers and deleted members show only the name' do
    @member.change_charge('fc', @fc)
    @member.update!(gender: false)
    @me.admin.role_admin.update!(role: Role.create!(role: 'reader', title: 'r'))
    get admin_user_path(@member)
    assert_select '.inline-button', 0
    assert_select '.info-list dd', '상담일'
    assert_equal %w[김회원 여], css_select('.name-fields dd').map(&:text)
    assert_select '.name-fields dd svg.gender-icon.female', 1
    charge 'fc', ''
    assert_response :forbidden
    assert @member.reload.user_fc
    @me.admin.role_admin.update!(role: Role.find_by!(role: 'super_administrator'))
    @member.update!(enable: false)
    get admin_user_path(@member)
    assert_select '.inline-button', 0
  end

  private

  def charge(kind, admin_id)
    patch field_admin_user_path(@member), params: { field: kind, value: admin_id }, as: :turbo_stream
  end
end
