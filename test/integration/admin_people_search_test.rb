require 'test_helper'
require 'test_helpers/admin_setup'

class AdminPeopleSearchTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    @me = create_admin(@branch)
    post user_session_path, params: { user: { email: @me.email, password: PASSWORD } }
  end

  test 'finds members by name or phone and keeps the search on the links' do
    kim = User.create!(branch: @branch, name: '김하나', phone: '01012345678')
    lee = User.create!(branch: @branch, name: '이두리', phone: '010-9999-1234')
    User.create!(branch: create_branch('b2'), name: '김타점', phone: '01012340000')
    User.create!(branch: @branch, name: '김탈퇴', enable: false)

    { '김' => [kim], ' 하나 ' => [kim], '1234' => [lee, kim], '1234-5678' => [kim], '99991234' => [lee], '%' => [], '-' => [], '없는이름' => [] }.each do |word, found|
      get admin_root_path(search_word: word)
      assert_response :success
      assert_equal found.map(&:name), names('#user-list'), word
      assert_select '.people-search input[name=search_word]' do |inputs|
        assert_equal word, inputs.first['value']
      end
      assert_select '.people-list-header', /검색결과\s*#{found.size}명/
      assert_match '검색된 사람이 없습니다', response.body if found.empty?
    end

    get admin_root_path(search_word: '김')
    assert_select "#user-list a[href='#{admin_user_path(kim, search_word: '김')}']"
    [admin_user_path(kim, search_word: '김'), admin_home_memos_path(kim, search_word: '김'), edit_admin_user_path(kim, search_word: '김')].each do |path|
      get path
      assert_response :success
      assert_equal ['김하나'], names('#user-list')
      assert_select ".sub-nav a[href='#{admin_home_enrolls_path(kim, search_word: '김')}']"
    end
  end

  test 'employees are not listed as members until they are deleted' do
    User.create!(branch: @branch, name: '일반회원')
    staff = create_admin(@branch, email: 'staff@example.com')
    staff.update!(name: '직원계정')
    [admin_root_path, admin_users_path, admin_searches_path].each do |path|
      get path
      assert_match '일반회원', response.body
      assert_no_match(/직원계정/, response.body, path)
    end
    get admin_root_path(search_word: '직원계정')
    assert_empty names('#user-list')

    # 삭제된 직원의 계정은 회원 목록에서 지울 수 있게 다시 나온다.
    staff.admin.soft_delete
    get admin_root_path
    assert_includes names('#user-list'), '직원계정'

    # 회원이 한 명도 없어도 화면이 열린다.
    User.members.where(branch: @branch).update_all(enable: false)
    [admin_root_path, admin_searches_path].each { |path| get(path) && assert_response(:success, path) }
    assert_empty User.members.where(branch: @branch, enable: true)
  end

  test 'shows only the members in my charge, by duty, and remembers it per account' do
    mine, taught, = %w[담당 강습 남].map { |name| User.create!(branch: @branch, name: name) }
    UserFc.create!(user: mine, admin: @me.admin)
    UserTrainer.create!(user: taught, admin: @me.admin)
    everyone = User.members.where(branch: @branch).count
    cookies["only_my_users_#{@me.admin.id}"] = '1'
    get admin_root_path
    assert_select '#people_search_mine', 0
    assert_equal everyone, names('#user-list').size

    { [true, false] => %w[담당], [false, true] => %w[강습], [true, true] => %w[강습 담당] }.each do |(fc, trainer), found|
      @me.admin.update!(is_fc: fc, is_trainer: trainer)
      [admin_root_path, admin_users_path, admin_user_path(mine), admin_home_memos_path(mine), edit_admin_user_path(mine)].each do |path|
        get path
        assert_response :success
        assert_select '#people_search_mine[checked]'
        assert_equal found, names('#user-list'), path
        assert_select '.people-list-header', /내 회원\s*#{found.size}명/
      end
    end
    get admin_root_path(search_word: '담')
    assert_equal %w[담당], names('#user-list')
    get admin_root_path(search_word: '남')
    assert_match '내 회원 중에 검색된 사람이 없습니다', response.body
    UserFc.delete_all
    UserTrainer.delete_all
    get admin_root_path
    assert_match '담당하는 회원이 없습니다', response.body

    cookies["only_my_users_#{@me.admin.id}"] = '0'
    cookies["only_my_users_#{@me.admin.id + 1}"] = '1'
    get admin_root_path
    assert_select '#people_search_mine:not([checked])'
    assert_equal everyone, names('#user-list').size
  end

  test 'the trainer chosen in the member form is saved, changed and cleared' do
    member = User.create!(branch: @branch, name: '김회원')
    first, second = %w[강사일 강사이].map { |name| Admin.create!(branch: @branch, name: name, is_trainer: true) }
    [first.id, second.id, second.id, nil].each do |id|
      patch admin_user_path(member), params: { user: { name: member.name, user_trainer_attributes: { admin_id: id.to_s } } }
      assert_equal [id].compact, UserTrainer.where(user_id: member.id).pluck(:admin_id)
    end
    post admin_users_path, params: { user: { name: '새회원', user_trainer_attributes: { admin_id: first.id } } }
    assert_equal first, User.find_by!(name: '새회원').user_trainer.admin
    post admin_users_path, params: { user: { name: '무담당', user_trainer_attributes: { admin_id: '' } } }
    assert_nil User.find_by!(name: '무담당').user_trainer
  end

  test 'finds employees by name, phone and duty and keeps it on the tabs' do
    fc = Admin.create!(branch: @branch, name: '박상담', phone: '01055556666', is_fc: true)
    trainer = Admin.create!(branch: @branch, name: '박운동', phone: '01077778888', is_trainer: true)
    Admin.create!(branch: create_branch('b2'), name: '박타점')

    { { search_word: '박' } => [trainer, fc], { search_word: '5555-6666' } => [fc], { duty: 'trainer' } => [trainer],
      { search_word: '박', duty: 'fc' } => [fc], { search_word: '없음' } => [] }.each do |search, found|
      get admin_employees_path(search)
      assert_response :success
      assert_equal found.map(&:name), names('.table'), search
    end
    assert_match '검색된 사람이 없습니다', response.body

    get admin_employee_users_path(fc, search_word: '박', duty: 'fc')
    assert_response :success
    assert_equal ['박상담'], css_select('aside table a').map { |a| a.text.strip }
    assert_select ".sub-nav a[href='#{admin_employee_counsels_path(fc, duty: 'fc', search_word: '박')}']"
  end

  test 'the employee list shows the status and is searched by it, also on the FC tabs' do
    left = Admin.create!(branch: @branch, name: '박퇴사', status: 'R', is_fc: true)
    away = Admin.create!(branch: @branch, name: '박휴직', status: 'L')
    get admin_employees_path
    assert_equal %w[휴직 퇴사 재직], css_select('#employee-list .badge').map(&:text)
    { 'H' => [@me.admin], 'R' => [left], 'L' => [away], 'X' => [away, left, @me.admin] }.each do |status, found|
      get admin_employees_path(employee_status: status)
      assert_equal found.map(&:name), names('.table'), status
    end
    # 담당회원 탭의 상태(유효, 만료) 검색과 섞이지 않는다.
    get admin_employee_users_path(left, employee_status: 'R', status: 'available')
    assert_response :success
    assert_equal ['박퇴사'], names('.table')
    assert_select '#people_search_status option[selected][value=R]'
    assert_select '#s_status option[selected][value=available]'
  end

  test 'the employee search is closed at first and then follows the cookie' do
    { nil => [true, false], '1' => [false, false], '0' => [true, true] }.each do |saved, (closed, closed_while_searching)|
      cookies[:employee_search_open] = saved if saved
      { {} => closed, { search_word: '상담' } => closed_while_searching }.each do |search, hidden|
        get admin_employees_path(search)
        assert_select '#employee_search_body[hidden]', hidden ? 1 : 0
        assert_select "#employee_search [aria-expanded=#{!hidden}]", 1
      end
    end
  end

  test 'the member search is open at first and then follows its own cookie' do
    User.create!(branch: @branch, name: '김하나')
    cookies[:employee_search_open] = '0'
    { nil => 0, '0' => 1, '1' => 0 }.each do |saved, hidden|
      cookies[:member_search_open] = saved if saved
      get admin_root_path
      assert_select '#member_search_body', 1
      assert_select '#member_search_body[hidden]', hidden
    end
  end

  private

  def names(list)
    css_select("aside #{list} a").map { |a| a.text.strip }
  end
end
