require 'test_helper'
require 'test_helpers/admin_setup'

class AdminEmployeesTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    create_sales_masters
    { 1 => 'month', 2 => 'week', 3 => 'day' }.each { |id, title| PeriodType.find_or_create_by!(id: id) { |t| t.title = title } }
    @fc = Admin.create!(branch: @branch, name: '이FC', is_fc: true)
    @other = Admin.create!(branch: @branch, name: '최FC', is_fc: true)
    @trainer = Admin.create!(branch: @branch, name: '박강사', is_trainer: true)
    @course = Course.create!(product: Product.create!(branch: @branch, title: '헬스', price: 20_000))
    log_in create_admin(@branch)
  end

  test 'every link on the employee screens, pagination included, stays under employees' do
    12.times { |i| Admin.create!(branch: @branch, name: "직원#{i}") }
    [admin_employees_path, admin_employees_path(page: 2), admin_employee_path(@fc), edit_admin_employee_path(@fc), new_admin_employee_path,
     admin_employee_users_path(@fc), admin_employee_counsels_path(@fc)].each do |path|
      get path
      assert_response :success, path
      links = css_select('a[href], form[action]').map { |tag| tag['href'] || tag['action'] }
      assert_empty links.grep(%r{/admin/admins(/|\?|\z)}), path
      next if path == new_admin_employee_path

      pages = css_select('.pagination a[href]').map { |a| a['href'] }.reject { |href| href == '#' }
      assert pages.any?, path
      assert pages.all? { |href| href.start_with?('/admin/employees') }, "#{path}: #{pages}"
    end
    get admin_employees_path(search_word: '직원', duty: '')
    page = css_select('.pagination a[href*="page=2"]').first['href']
    assert_match(/search_word=/, page)
    get page
    assert_response :success
  end

  test 'only an FC has the member and counsel tabs' do
    [admin_employee_path(@fc), admin_employee_users_path(@fc), admin_employee_counsels_path(@fc), edit_admin_employee_path(@fc)].each do |path|
      get path
      assert_response :success
      assert_equal %w[기본정보 담당회원 상담회원], css_select('.sub-nav a span').map(&:text)
      assert_select '.sub-nav a.active', 1
      assert_select '.user_sub .translation_missing', 0
    end
    get admin_employee_path(@trainer)
    assert_equal %w[기본정보], css_select('.sub-nav a span').map(&:text)
    [admin_employee_users_path(@trainer), admin_employee_counsels_path(@trainer)].each do |path|
      get path
      assert_redirected_to admin_employee_path(@trainer)
    end
    get admin_employee_users_path(@fc)
    assert_select "#employee-list a[href='#{admin_employee_users_path(@other)}']"
    get admin_employee_path(@fc)
    assert_select "#employee-list a[href='#{admin_employee_path(@other)}']"
  end

  test 'lists members with status, period and transaction date' do
    using = member('이용', enrolls: [[2, -100, -40], [6, -10, 170]])
    past = member('지난', enrolls: [[3, -200, -100]])
    none = member('없음')
    long = member('긴', enrolls: [[12, 5, 370]])
    member('남의회원', fc: @other)
    member('탈퇴').update!(enable: false)

    get admin_employee_users_path(@fc)
    assert_equal [long, none, past, using].map(&:id), listed
    assert_select '.summary', text: /4명/
    assert_equal %w[유효 12개월], cells(0)[2, 2]
    assert_equal ['만료', '-', ''], cells(1)[2, 3]
    assert_equal %w[만료 3개월], cells(2)[2, 2]
    assert_equal ['유효', '6개월', I18n.l(Date.current - 10)], cells(3)[2, 3]

    { { status: 'available' } => [long, using], { status: 'expired' } => [none, past], { period: '-' } => [none], { period: '1' } => [],
      { period: '3' } => [past], { period: '6' } => [using], { period: '12' } => [long], { period: '24' } => [],
      { status: 'expired', period: '3' } => [past], { status: 'x', period: 'y' } => [long, none, past, using] }.each do |search, expected|
      get admin_employee_users_path(@fc, search)
      assert_equal expected.map(&:id), listed, search.inspect
    end
  end

  test 'a cancelled order does not count' do
    user = member('취소', enrolls: [[1, -1, 28]])
    user.orders.first.update!(enable: false)
    get admin_employee_users_path(@fc, status: 'available')
    assert_empty listed
    get admin_employee_users_path(@fc, period: '-')
    assert_equal [user.id], listed
  end

  test 'changes or clears the FC of the chosen members only' do
    a, b, c = Array.new(3) { |i| member("회원#{i}") }
    foreign = member('남의회원', fc: @other)
    change_users(select_ids: [a.id, foreign.id], change_fc_id: @other.id)
    assert_redirected_to admin_employee_users_path(@fc)
    assert_equal [@other, @fc, @fc, @other], [a, b, c, foreign].map { |u| fc_of(u) }

    change_users(select_mode: 'all', unselect_ids: [b.id], change_fc_id: 0)
    assert_equal [@fc, nil], [b, c].map { |u| fc_of(u) }

    change_users(change_fc_id: 0)
    assert_equal '회원을 선택해주세요', flash[:alert]
    assert_equal @fc, fc_of(b)

    stranger = Admin.create!(branch: create_branch('b2'), name: '타지점', is_fc: true)
    [stranger.id, @trainer.id, ''].each do |id|
      change_users(select_ids: [b.id], change_fc_id: id)
      assert_response :not_found
    end
    assert_equal @fc, fc_of(b)
    get admin_employee_users_path(stranger)
    assert_response :not_found
  end

  test 'odd and even pages and the search are respected' do
    users = Array.new(23) { |i| member("회원#{i}") }.reverse
    change_users(select_mode: 'even', unselect_ids: [users[10].id], select_ids: [users[0].id], change_fc_id: @other.id)
    assert_equal [users[0], *users[11..19]].map(&:id).sort, UserFc.where(admin_id: @other.id).pluck(:user_id).sort

    enrolled = member('수강', enrolls: [[1, 0, 29]])
    change_users(select_mode: 'all', status: 'available', change_fc_id: 0)
    assert_redirected_to admin_employee_users_path(@fc, status: 'available')
    assert_nil fc_of(enrolled)
    assert_equal 13, UserFc.where(admin_id: @fc.id).count
  end

  test 'lists managed counsels and changes their manager' do
    user = member('김회원')
    mine = counsel(manager: @fc, user: user, complete: true)
    visitor = counsel(manager: @fc, user_name: '박방문', user_phone: '010-3333-4444', counsel_type: 'E')
    foreign = counsel(manager: @other, user: user)

    get admin_employee_counsels_path(@fc)
    assert_equal [visitor.id, mine.id], listed
    assert_equal ['박방문 / 010-3333-4444', '처리중', '방문'], cells(0)[1, 3]
    assert_equal %w[처리완료 전화], cells(1)[2, 2]
    assert_select "#employee_people_table a[href='#{admin_user_path(user)}']"
    assert_select "#employee_people_table a[href='#{admin_temp_user_path(visitor.temp_user)}']"
    get admin_employee_counsels_path(@fc, complete: '0')
    assert_equal [visitor.id], listed
    get admin_employee_counsels_path(@fc, counsel_type: 'A')
    assert_equal [mine.id], listed

    patch admin_employee_counsels_path(@fc), params: { select_ids: [mine.id, foreign.id], change_fc_id: 0 }
    assert_equal [nil, @fc.id, @other.id], [mine, visitor, foreign].map { |c| c.reload.manager_id }
    patch admin_employee_counsels_path(@fc), params: { select_mode: 'all', change_fc_id: @other.id }
    assert_equal @other.id, visitor.reload.manager_id
  end

  test 'the FC chosen in the member form is saved, kept and cleared' do
    post admin_users_path, params: { user: { name: '신규', phone: '01099998888', user_fc_attributes: { admin_id: @fc.id } } }
    user = User.last
    assert_equal @fc, fc_of(user)
    patch admin_user_path(user), params: { user: { name: '개명' } }
    assert_equal @fc, fc_of(user)
    patch admin_user_path(user), params: { user: { user_fc_attributes: { admin_id: @other.id } } }
    assert_equal [@other.id], UserFc.where(user_id: user.id).pluck(:admin_id)
    patch admin_user_path(user), params: { user: { user_fc_attributes: { admin_id: '' } } }
    assert_nil fc_of(user)
    assert_difference('User.count', 1) { post admin_users_path, params: { user: { name: 'FC없음', user_fc_attributes: { admin_id: '' } } } }
    assert_nil fc_of(User.last)
  end

  test 'a member without a company name can be opened' do
    user = member('회사없음')
    UserAdditional.create!(user: user)
    get admin_user_path(user)
    assert_response :success
  end

  test 'a reader cannot open the tabs' do
    delete destroy_user_session_path
    log_in create_admin(@branch, email: 'reader@example.com', role: 'reader')
    get admin_employee_users_path(@fc)
    assert_response :forbidden
    change_users(select_mode: 'all', change_fc_id: 0)
    assert_response :forbidden
  end

  private

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end

  # enrolls: [[개월수, 시작(오늘부터 며칠), 종료]]
  def member(name, fc: @fc, enrolls: [])
    user = User.create!(branch: @branch, name: name)
    UserFc.create!(user: user, admin: fc)
    enrolls.each do |quantity, from, to|
      enroll = Enroll.new(user_id: user.id, course_id: @course.id, quantity: quantity, start_date: Date.current + from, end_date: Date.current + to,
                          transaction_date: Date.current + from, price: 1_000)
      assert enroll.save_sale(@branch.id), enroll.errors.full_messages.inspect
    end
    user
  end

  def counsel(**attributes)
    Counsel.create!(branch: @branch, registered_date: Date.current, counsel_content_attributes: { content: '문의' }, **attributes)
  end

  def fc_of(user)
    UserFc.find_by(user_id: user.id)&.admin
  end

  def listed
    css_select('#employee_people_table tbody input').map { |input| input['value'].to_i }
  end

  def cells(row)
    css_select('#employee_people_table tbody tr')[row].css('td').map { |td| td.text.strip }
  end

  def change_users(**params)
    patch admin_employee_users_path(@fc), params: params
  end
end
