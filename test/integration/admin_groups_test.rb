require 'test_helper'
require 'test_helpers/admin_setup'

class AdminGroupsTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    [1, 2, 3].each { |id| ServiceLevel.create!(id: id, title: "level#{id}") }
    @branch = create_branch('본점')
    @branch.company.update!(service_level_id: 2)
    @me = create_admin(@branch)
    @group = Group.create!(branch: @branch, title: 'VIP')
    post user_session_path, params: { user: { email: @me.email, password: PASSWORD } }
  end

  test 'the tab comes after the members unless the company is on the free level' do
    { 1 => %w[회원 입출입], 2 => %w[회원 그룹 입출입 검색], 3 => %w[회원 그룹 입출입 검색] }.each do |level, tabs|
      @branch.company.update!(service_level_id: level)
      get admin_root_path
      assert_equal tabs, css_select('#admin-header .section-tab').map(&:text), level
      get admin_groups_path
      assert_response level == 1 ? :forbidden : :success
      assert_select '#admin-header .section-tab.active', '그룹' unless level == 1
      assert_select '#main-menu li.active', /회원/ unless level == 1
      assert_no_difference('Group.count') { post admin_groups_path, params: { group: { title: 'x' } } } if level == 1
    end
  end

  test 'roles that cannot see groups cannot change them either' do
    Role::RANKS.each_with_index do |role, rank|
      @me.admin.role_admin.update!(role: Role.find_or_create_by!(role: role) { |r| r.title = role })
      allowed = rank < 4
      get admin_root_path
      assert_select '#admin-header .section-tab', { text: '그룹', count: allowed ? 1 : 0 }, role
      get admin_groups_path
      assert_response allowed ? :success : :forbidden, role
      patch admin_group_path(@group), params: { group: { title: role } }
      assert_equal allowed, @group.reload.title == role, role
      next if allowed

      delete admin_group_path(@group)
      assert_response :forbidden
    end
  end

  test 'a group is registered, edited and deleted while its members stay' do
    assert_difference('Group.count', 1) { post admin_groups_path, params: { group: { title: '새그룹', description: '설명글' } } }
    group = Group.last
    assert_equal @branch, group.branch
    follow_redirect!
    assert_select '.group-description', '설명글'
    ['', 'VIP'].each do |title|
      assert_no_difference('Group.count') { post admin_groups_path, params: { group: { title: title } } }
      assert_response :unprocessable_entity
      patch admin_group_path(group), params: { group: { title: title } }
      assert_response :unprocessable_entity
    end
    member = User.create!(branch: @branch, name: '김회원', user_group_attributes: { group_id: group.id })
    User.create!(branch: @branch, name: '탈퇴', enable: false, user_group_attributes: { group_id: group.id })
    get admin_group_path(group)
    assert_equal ['VIP 0', '새그룹 1'], css_select('#group-bar nav a').map(&:text)
    assert_select '#group-bar a.active', /새그룹/
    assert_match '회원이 1명', css_select('#group-bar .danger').first['data-turbo-confirm']
    assert_no_difference('User.count') { delete admin_group_path(group) }
    assert_redirected_to admin_groups_path
    assert_nil User.find(member.id).group
    get admin_user_path(member)
    assert_response :success
  end

  test 'the menu opens the lists of the first group and the forms open as popups' do
    get admin_groups_path
    assert_select '#group-bar a.active', /VIP/
    assert_select '#group-others li'
    assert_select "#group-bar .card-tools a[data-action='modal#open']", 2
    [new_admin_group_path(popup: true), edit_admin_group_path(@group, popup: true)].each do |path|
      get path
      assert_select 'form#group-form .modal-body input[type=text]', 2
      assert_select '#main-menu', 0
    end
    post admin_groups_path, params: { group: { title: 'VIP' } }, as: :turbo_stream
    assert_response :unprocessable_entity
    assert_match 'target="group-form"', response.body
    @group.destroy
    get admin_groups_path
    assert_response :success
    assert_select '#group-transfer', 0
    assert_select "#group-bar .card-tools a", 1
  end

  test 'members are put into the group and taken out' do
    vip2 = Group.create!(branch: @branch, title: 'VIP2')
    a, b, c = %w[가나 다라 마바].map { |name| User.create!(branch: @branch, name: name) }
    gone = User.create!(branch: @branch, name: '탈퇴', enable: false)
    other = User.create!(branch: create_branch('b2'), name: '남의회원')
    b.create_user_group!(group: vip2)
    move = ->(way, side, people) { patch members_admin_group_path(@group), params: { move: way, user_ids: { side => people.map(&:id) } }, as: :turbo_stream }
    names = -> { @group.users.reload.order(:id).map(&:name) }

    get admin_group_path(@group)
    assert_equal %w[가나 다라 마바], css_select('#group-others .transfer-name').map { |n| n.children.first.text } & %w[가나 다라 마바 탈퇴 남의회원]
    assert_select '#group-others li', /다라.*VIP2/m
    move.('add', :others, [a, b, gone, other])
    assert_response :success
    assert_match '2명을 그룹에 넣었습니다', response.body
    assert_equal %w[가나 다라], names.call
    assert_equal 1, UserGroup.where(user: b).count
    move.('add', :others, [a])
    assert_match '0명을', response.body
    move.('remove', :members, [a, c])
    assert_match '1명을 그룹에서 뺐습니다', response.body
    assert_equal %w[다라], names.call
    move.('add', :others, [])
    assert_equal %w[다라], names.call

    patch members_admin_group_path(@group), params: { move: 'add', user_ids: { others: [c.id] } }
    assert_redirected_to admin_group_path(@group)
    get admin_group_path(@group, others: { word: '가' }, members: { word: '마바' })
    assert_equal [['가나'], ['마바']], %w[others members].map { |side| css_select("#group-#{side} .transfer-name").map { |n| n.children.first.text } }

    patch members_admin_group_path(Group.create!(branch: other.branch, title: 'x')), params: { move: 'add', user_ids: { others: [a.id] } }
    assert_response :not_found
    @branch.company.update!(service_level_id: 1)
    move.('add', :others, [a])
    assert_response :forbidden
    assert_nil a.reload.group
  end

  test 'long lists are split into pages and an emptied last page falls back' do
    people = Array.new(51) { |i| User.create!(branch: @branch, name: format('회원%02d', i)) }
    @group.add_users(User.where(id: people))
    get admin_group_path(@group, members: { page: 2 })
    assert_select '#group-members li', 1
    patch members_admin_group_path(@group), params: { move: 'remove', user_ids: { members: [people.last.id] }, members: { page: 2 } }, as: :turbo_stream
    assert_equal 50, response.body.scan('user_ids[members][]').size
  end

  test 'the member form chooses the group' do
    member = User.create!(branch: @branch, name: '김회원')
    get edit_admin_user_path(member)
    assert_select "select[name='user[user_group_attributes][group_id]'] option", 2
    save = ->(id) { patch admin_user_path(member), params: { user: { name: '김회원', user_group_attributes: { group_id: id } } } }
    save.(@group.id)
    assert_equal @group, member.reload.group
    get edit_admin_user_path(member)
    assert_select "option[selected][value='#{@group.id}']", 'VIP'
    save.(Group.create!(branch: create_branch('b2'), title: 'x').id)
    assert_response :unprocessable_entity
    assert_equal @group, member.reload.group
    save.('')
    assert_nil member.reload.group
    assert_equal 0, UserGroup.count
    post admin_users_path, params: { user: { name: '새회원', user_group_attributes: { group_id: @group.id } } }
    assert_equal @group, User.find_by!(name: '새회원').group

    @branch.company.update!(service_level_id: 1)
    get edit_admin_user_path(member)
    assert_select "select[name*='user_group_attributes']", 0
    save.(@group.id)
    assert_nil member.reload.group
  end

  test 'the member list is filtered by the group tab and remembers it' do
    a, b = %w[김하나 김두리].map { |name| User.create!(branch: @branch, name: name) }
    @group.add_users(User.where(id: a))
    empty = Group.create!(branch: @branch, title: '빈그룹')
    names = -> { css_select('#user-list tbody a').map { |link| link.text.strip } }
    active = -> { css_select('.group-tabs a.active').map(&:text) }

    get admin_root_path
    assert_equal %w[전체 VIP 빈그룹 비소속], css_select('.group-tabs a').map(&:text)
    assert_equal ['전체'], active.call
    assert_includes names.call, '김두리'
    get admin_root_path(group_id: @group.id)
    [admin_root_path, admin_users_path, admin_user_path(a), admin_home_memos_path(a), edit_admin_user_path(a), admin_root_path(search_word: '김')].each do |path|
      get path
      assert_equal [['VIP'], ['김하나']], [active.call, names.call], path
    end
    assert_select ".group-tabs a[href*='search_word']", 4
    get admin_root_path(search_word: '두리')
    assert_match '이 그룹에는 검색된 사람이 없습니다', response.body
    get admin_employees_path
    assert_select '.group-tabs', 0
    get admin_root_path(group_id: empty.id)
    assert_match '그룹에 회원이 없습니다', response.body

    other = Group.create!(branch: create_branch('b2'), title: 'x')
    [-> { get admin_root_path(group_id: 'all') }, -> { get admin_root_path(group_id: other.id) },
     -> { get admin_root_path(group_id: empty.id); empty.destroy; get admin_root_path }].each do |change|
      change.call
      assert_equal ['전체'], active.call
      assert_includes names.call, '김두리'
    end

    get admin_root_path(group_id: @group.id)
    delete destroy_user_session_path
    post user_session_path, params: { user: { email: @me.email, password: PASSWORD } }
    get admin_root_path
    assert_equal ['전체'], active.call
    get admin_root_path(group_id: @group.id)
    @branch.company.update!(service_level_id: 1)
    get admin_root_path
    assert_select '.group-tabs', 0
    assert_includes names.call, '김두리'
  end

  test 'the last tab lists the members without a group' do
    a, b = %w[김하나 김두리].map { |name| User.create!(branch: @branch, name: name) }
    hidden = User.create!(branch: @branch, name: '김숨김')
    @group.add_users(User.where(id: a))
    Group.create!(branch: @branch, title: '숨긴그룹', enable: false).add_users(User.where(id: hidden))
    names = -> { css_select('#user-list tbody a').map { |link| link.text.strip } }

    get admin_root_path(group_id: 'none')
    [admin_root_path, admin_user_path(b), admin_home_memos_path(b)].each do |path|
      get path
      assert_equal ['비소속'], css_select('.group-tabs a.active').map(&:text), path
      assert_equal %w[김두리 김숨김], names.call.sort, path
      assert_select '.people-list-header', /비소속.*2명/m
    end
    get admin_root_path(search_word: '하나')
    assert_match '그룹이 없는 회원 중에는 검색된 사람이 없습니다', response.body
    @group.add_users(User.where(branch: @branch))
    get admin_root_path
    assert_match '그룹이 없는 회원이 없습니다', response.body

    @branch.update!(use_group: false)
    get admin_root_path
    assert_select '.group-tabs', 0
    assert_equal 3, names.call.size
    @branch.update!(use_group: true)
    get admin_root_path(group_id: 'all')
    assert_equal 3, names.call.size
  end

  test 'the member list shows the group of each member only on the all tab' do
    a, b = %w[김하나 김두리].map { |name| User.create!(branch: @branch, name: name) }
    @group.add_users(User.where(id: a))
    group_of = ->(user) { css_select("#user-list tr:has(#list_name_user_#{user.id}) td:last-child .badge").map(&:text) }

    [admin_root_path, admin_user_path(b)].each do |path|
      get path
      assert_select '#user-list th:last-child', '그룹'
      assert_equal [['VIP'], []], [group_of.call(a), group_of.call(b)], path
    end
    [@group.id, 'none'].each do |id|
      get admin_root_path(group_id: id)
      assert_select '#user-list th', { text: '그룹', count: 0 }
      assert_select '#user-list .badge', 0
    end
    get admin_root_path(group_id: 'all')
    assert_equal ['VIP'], group_of.call(a)
    @branch.update!(use_group: false)
    get admin_root_path
    assert_select '#user-list th', { text: '그룹', count: 0 }
    assert_select '#user-list .badge', 0
  end

  test 'groups show only when both the level and the branch allow them' do
    member = User.create!(branch: @branch, name: '김회원', user_group_attributes: { group_id: @group.id })
    [[1, true, false], [1, false, false], [2, true, true], [2, false, false], [3, true, true], [nil, true, true]].each do |level, use, shown|
      @branch.company.update!(service_level_id: level)
      @branch.update!(use_group: use)
      get admin_user_path(member)
      assert_select '#admin-header .section-tab', { text: '그룹', count: shown ? 1 : 0 }, [level, use]
      assert_select '.group-tabs', shown ? 1 : 0
      assert_select '.profile-card .badge', { text: 'VIP', count: shown ? 1 : 0 }
      get edit_admin_user_path(member)
      assert_select "select[name*='user_group_attributes']", shown ? 1 : 0
      get admin_groups_path
      assert_response shown ? :success : :forbidden
    end
    assert_equal @group, member.reload.group
  end

  test 'after moving to another branch its own setting counts' do
    second = create_branch('2호점').tap { |branch| branch.update!(company: @branch.company, use_group: false) }
    get admin_groups_path
    assert_response :success
    patch admin_branch_switch_path, params: { branch_id: second.id }
    get admin_groups_path
    assert_response :forbidden
    @branch.update!(use_group: false)
    second.update!(use_group: true)
    get admin_groups_path
    assert_response :success
    patch admin_branch_switch_path, params: { branch_id: @branch.id }
    get admin_groups_path
    assert_response :forbidden
  end

  test 'the branch page shows the use of groups and the form changes it unless the company is on the free level' do
    get admin_branch_path(@branch)
    assert_select '#show-branch .info-list div', /그룹 사용\s*사용\z/
    get edit_admin_branch_path(@branch)
    assert_select "input[type=checkbox][name='branch[use_group]'][checked]"
    patch admin_branch_path(@branch), params: { branch: { title: '본점', use_group: '0' } }
    assert_not @branch.reload.use_group
    follow_redirect!
    assert_select '#show-branch .info-list div', /그룹 사용\s*사용 안 함/

    @branch.company.update!(service_level_id: 1)
    get admin_branch_path(@branch)
    assert_no_match '그룹 사용', response.body
    [edit_admin_branch_path(@branch), new_admin_branch_path].each do |path|
      get path
      assert_response :success
      assert_select "input[name='branch[use_group]']", 0
    end
    patch admin_branch_path(@branch), params: { branch: { title: '본점', use_group: '1' } }
    assert_not @branch.reload.use_group
  end

  test 'the branch list shows the payments and switches the use of groups' do
    second = create_branch('2호점').tap { |branch| branch.update!(company: @branch.company, use_group: false) }
    other = create_branch('남의지점')
    toggle = ->(branch, value) { patch use_group_admin_branch_path(branch), params: { branch: { use_group: value } }, as: :turbo_stream }
    get admin_branches_path
    assert_select '#branches tbody tr', 2
    assert_select '#branches tbody td', text: 'cash', count: 2
    assert_equal [second.id, @branch.id].zip([nil, 'checked']), css_select('#branches .form-switch input[type=checkbox]').map { |i| [i['id'][/\d+/].to_i, i['checked']] }

    toggle.(second, '1')
    assert_response :success
    assert_match "target=\"use_group_branch_#{second.id}\"", response.body
    assert second.reload.use_group
    toggle.(@branch, '0')
    assert_not @branch.reload.use_group
    get admin_groups_path
    assert_response :forbidden
    toggle.(other, '0')
    assert_response :not_found
    assert other.reload.use_group

    @me.admin.role_admin.update!(role: Role.create!(role: 'sub_administrator', title: 'x'))
    toggle.(@branch, '1')
    assert_response :forbidden
    @me.admin.role_admin.update!(role: Role.find_by!(role: 'super_administrator'))
    @branch.company.update!(service_level_id: 1)
    toggle.(@branch, '1')
    assert_response :forbidden
    assert_not @branch.reload.use_group
    get admin_branches_path
    assert_select '#branches .form-switch', 0
    assert_select '#branches tbody td', text: 'cash', count: 2
  end

  test 'groups of another branch are not found' do
    other = Group.create!(branch: create_branch('b2'), title: '남의그룹')
    get admin_group_path(other)
    assert_response :not_found
    patch admin_group_path(other), params: { group: { title: 'x' } }
    assert_response :not_found
    delete admin_group_path(other)
    assert_response :not_found
    assert_equal '남의그룹', other.reload.title
  end
end
