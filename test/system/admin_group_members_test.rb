require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminGroupMembersSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'members move between the two lists with the arrows' do
    branch = create_branch('b1')
    user = create_admin(branch)
    group = Group.create!(branch: branch, title: 'VIP')
    normal = Group.create!(branch: branch, title: 'Normal')
    %w[강하늘 김도윤 박서준 이지은 최유리].each_with_index { |name, i| User.create!(branch: branch, name: name, phone: "0100000100#{i}") }
    User.find_by!(name: '박서준').create_user_group!(group: normal)
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    page.driver.browser.manage.window.resize_to(1300, 1000)
    visit admin_groups_path
    assert_button '넣기', disabled: true
    assert_button '빼기', disabled: true
    within('#group-others') { check '김도윤'; check '박서준' }
    assert_button '넣기 2'
    # 한쪽에서 검색해도 다른 쪽에서 고른 것은 남는다.
    within('#group-members') { fill_in 'members[word]', with: '없음'; find('[type=submit]').click; assert_text '검색된 사람이 없습니다' }
    assert_button '넣기 2'
    within('#group-members') { fill_in 'members[word]', with: ''; find('[type=submit]').click; assert_text '그룹에 회원이 없습니다' }
    shot 'wide'
    click_button '넣기 2'
    assert_text '2명을 그룹에 넣었습니다.'
    within('#group-members') { assert_text '김도윤'; assert_text '박서준' }
    within('#group-others') { assert_no_text '김도윤' }
    assert_selector '#group-bar a.active', text: 'VIP 2'
    assert_button '넣기', disabled: true
    assert_operator box('#group-others')['right'], :<=, box('.transfer-arrows')['left']
    assert_operator box('.transfer-arrows')['right'], :<=, box('#group-members')['left']

    page.driver.browser.manage.window.resize_to(500, 1000)
    assert_operator box('#group-others')['bottom'], :<=, box('.transfer-arrows')['top']
    assert_operator box('.transfer-arrows')['bottom'], :<=, box('#group-members')['top']
    within('#group-members') { check '보이는 2명 모두 선택' }
    assert_button '빼기 2'
    execute_script("document.querySelector('#group-transfer').scrollIntoView()")
    shot 'narrow'
    within('#group-members') { uncheck '박서준' }
    click_button '빼기 1'
    assert_text '1명을 그룹에서 뺐습니다.'
    assert_equal ['박서준'], group.users.map(&:name)
    assert_empty normal.users
  end

  test 'the group tab of the member list stays while moving around' do
    branch = create_branch('b1')
    user = create_admin(branch)
    %w[VIP Special Normal].each { |title| Group.create!(branch: branch, title: title) }
    kim, = %w[김하나 이두리].map { |name| User.create!(branch: branch, name: name) }
    kim.create_user_group!(group: Group.first)
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path
    page.driver.browser.manage.window.resize_to(1400, 1000)

    visit admin_root_path
    assert_selector '.group-tabs a.active', text: '전체'
    click_link 'VIP'
    assert_selector '.people-list-header', text: 'VIP 1명'
    shot 'tabs'
    within('.person-tabs') { click_link '수강' }
    assert_current_path admin_home_enrolls_path(kim)
    assert_selector '.group-tabs a.active', text: 'VIP'
    visit admin_employees_path
    visit admin_root_path
    assert_selector '.people-list-header', text: 'VIP 1명'
    click_link '비소속'
    assert_selector '.people-list-header', text: '비소속 1명'
    shot 'tabs_none'
    click_link '전체'
    assert_selector '.people-list-header', text: '회원 2명'
  end

  test 'the switch of the branch list is saved at once' do
    branch = create_branch('b1')
    user = create_admin(branch)
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path
    page.driver.browser.manage.window.resize_to(1300, 700)
    visit admin_branches_path
    shot 'branches'
    switch = "use_group_input_branch_#{branch.id}"
    assert_selector "##{switch}[aria-label='b1 그룹 사용']"
    uncheck switch
    assert_selector '#branches .form-switch', text: '사용 안 함'
    assert_not branch.reload.use_group
    refresh
    assert_unchecked_field switch
    # 저장하지 못하면 원래대로 돌아온다.
    branch.company.update!(service_level: ServiceLevel.create!(id: 1, title: 'free'))
    execute_script("document.addEventListener('turbo:before-fetch-response', e => e.preventDefault())")
    find_field(switch).click
    assert_unchecked_field switch
    assert_not branch.reload.use_group
  end

  test 'list titles share one size and the current page number is white on the light theme' do
    branch = create_branch('b1')
    user = create_admin(branch)
    12.times { |i| User.create!(branch: branch, name: "회원#{i}") }
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path
    style = ->(selector, name) { evaluate_script("getComputedStyle(document.querySelector('#{selector}'))['#{name}']") }

    visit admin_messages_path
    size = style.('.list-title', 'fontSize')
    [admin_branches_path, admin_roles_path, admin_notices_path, admin_permissions_path, admin_enrolls_path, admin_orders_path, admin_accounts_path, admin_course_categories_path, admin_sports_wear_rentals_path, admin_counsel_edit_logs_path].each do |path|
      visit path
      assert_equal size, style.('.list-title', 'fontSize'), path
    end
    visit admin_root_path(page: 2)
    %w[light dark].each do |theme|
      execute_script("document.documentElement.dataset.bsTheme = '#{theme}'")
      sleep 0.3
      find('.pagination .active a').hover if theme == 'dark'
      assert_equal 'rgb(255, 255, 255)', style.('.pagination .active a', 'color'), theme
      next unless theme == 'light' && ENV['SHOT_DIR']

      execute_script("document.querySelector('.pagination').scrollIntoView({ block: 'center' })")
      shot 'pages'
      visit admin_enrolls_path
      execute_script("document.documentElement.dataset.bsTheme = 'light'")
      sleep 0.3
      shot 'enrolls'
      visit admin_root_path(page: 2)
    end
  end

  test 'groups are added, edited and deleted from the icons' do
    branch = create_branch('b1')
    user = create_admin(branch)
    Group.create!(branch: branch, title: 'VIP')
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path
    click_link '그룹'

    click_link '그룹 등록'
    within '#myModal.show' do
      assert_selector '#group_title:focus'
      fill_in '그룹명', with: 'VIP'
      click_button '등록'
      assert_selector '.alert-danger'
      sleep 0.4 if ENV['SHOT_DIR']
      shot 'popup'
      fill_in '그룹명', with: '새그룹'
      click_button '등록'
    end
    assert_selector '#group-bar a.active', text: '새그룹'
    assert_no_selector '.modal-backdrop'
    assert_no_selector '#myModal.show'

    click_link '그룹 수정'
    within '#myModal.show' do
      assert_selector '#group_title:focus'
      assert_field '그룹명', with: '새그룹'
      fill_in '그룹명', with: '바꾼그룹'
      click_button '저장'
    end
    assert_selector '#group-bar a.active', text: '바꾼그룹'
    assert_no_selector '.modal-backdrop'
    accept_confirm { click_link '삭제' }
    assert_no_selector '#group-bar a', text: '바꾼그룹'
    assert_selector '#group-bar a.active', text: 'VIP'
    assert_equal ['VIP'], Group.pluck(:title)
  end

  private

  def box(selector)
    evaluate_script("document.querySelector('#{selector}').getBoundingClientRect().toJSON()")
  end

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/group_#{name}.png") if ENV['SHOT_DIR']
  end
end
