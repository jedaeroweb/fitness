require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminPeopleSearchSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'searches members and employees between the photo and the list' do
    branch = create_branch('b1')
    user = create_admin(branch)
    user.admin.update!(is_fc: true)
    kim = User.create!(branch: branch, name: '김하나', phone: '01012345678')
    User.create!(branch: branch, name: '이두리', phone: '01099990000')
    UserFc.create!(user: kim, admin: user.admin)
    Admin.create!(branch: branch, name: '박운동', phone: '01077778888', is_trainer: true)
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_root_path
    assert_selector '.profile-card + #member_search + .people-list-header'
    shot 'member_open'
    fill_in 'search_word', with: "1234\n"
    assert_selector '.people-list-header', text: '검색결과 1명'
    assert_selector '.profile-name', text: '김하나'
    shot 'search_user'
    click_link '전체보기'
    assert_no_selector '.people-list-header', text: '검색결과'
    check '내 회원만 보기'
    assert_selector '.people-list-header', text: '내 회원 1명'
    shot 'mine'
    # 왼쪽 메뉴로 나갔다 와도, 새로고침해도 그대로다.
    visit admin_employees_path
    visit admin_root_path
    assert_checked_field '내 회원만 보기'
    assert_selector '.people-list-header', text: '내 회원 1명'
    uncheck '내 회원만 보기'
    assert_selector '.people-list-header', text: '회원 2명'
    refresh
    assert_unchecked_field '내 회원만 보기'
    check '내 회원만 보기'
    assert_selector '.people-list-header', text: '내 회원 1명'
    fill_in 'search_word', with: '없는이름'
    find('.people-search button').click
    assert_text '내 회원 중에 검색된 사람이 없습니다'
    shot 'search_none'

    # 회원 검색은 처음에 열려 있고, 닫으면 옮겨 다녀도 닫혀 있다. 직원 검색과는 따로 기억한다.
    click_link '전체보기', match: :first
    assert_field 'people_search_word'
    find('#member_search .card-header').click
    shot 'member_closed'
    click_link '김하나'
    assert_current_path admin_user_path(kim)
    assert_no_field 'people_search_word'
    within('.person-tabs') { click_link '수강' }
    assert_current_path admin_home_enrolls_path(kim)
    assert_no_field 'people_search_word'
    find('#member_search .card-header').click
    refresh
    assert_field 'people_search_word'

    visit admin_employees_path
    assert_selector '.profile-card + #employee_search'
    assert_no_field 'people_search_word'
    shot 'search_closed'
    find('#employee_search .card-header').click
    assert_equal 'people_search_word', evaluate_script('document.activeElement.id')
    # 큰 화면에서는 한 줄에 둘, 좁으면 위아래로 나온다.
    size = page.driver.browser.manage.window.size
    { 1920 => true, 1300 => false }.each do |width, together|
      page.driver.browser.manage.window.resize_to(width, 1000)
      sleep 0.3 # 창 크기가 바뀌기를 기다린다.
      tops = evaluate_script("['people_search_duty', 'people_search_status'].map(id => document.getElementById(id).getBoundingClientRect().top)")
      assert_equal together, tops.uniq.one?, width
      shot "selects_#{width}"
    end
    page.driver.browser.manage.window.resize_to(size.width, size.height)
    select '트레이너', from: 'people_search_duty'
    assert_selector '.people-list-header', text: '검색결과 1명'
    assert_selector '.profile-name', text: '박운동'
    assert_field 'people_search_word'
    shot 'search_admin'
    find('#employee_search .card-header').click
    assert_no_field 'people_search_word'
    click_link '전체보기'
    assert_no_selector '.people-list-header', text: '검색결과'
    assert_no_field 'people_search_word'

    # 열거나 닫은 상태는 다른 화면으로 옮겨도, 새로고침해도, 뒤로 가도 그대로다.
    within('#employee_search ~ *', text: '상담사', match: :first) { click_link '상담사' }
    assert_selector '.profile-name', text: '상담사'
    assert_no_field 'people_search_word'
    find('#employee_search .card-header').click
    assert_field 'people_search_word'
    click_link '담당회원'
    assert_current_path admin_employee_users_path(user.admin)
    assert_field 'people_search_word'
    assert_selector '#employee_search .card-header[aria-expanded=true]'
    refresh
    assert_field 'people_search_word'
    find('#employee_search .card-header').click
    go_back
    assert_current_path admin_employee_path(user.admin)
    assert_no_field 'people_search_word'
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
