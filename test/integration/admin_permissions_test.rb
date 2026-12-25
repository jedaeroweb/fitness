require 'test_helper'
require 'test_helpers/admin_setup'

# 역할관리, 권한관리
class AdminPermissionsTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    @roles = Role::RANKS.index_with { |role| Role.default(role) || Role.create!(role: role, title: role) }
    create_sales_masters
    @boss = create_admin(@branch)
    @staff = create_admin(@branch, email: 'staff@example.com', role: 'sub_operator')
    @member = User.create!(branch: @branch, name: '김회원', phone: '01011112222')
    log_in @boss
  end

  test 'a role loses and gains features on every screen, not only in the menu' do
    get admin_permissions_path(role_id: @roles['sub_operator'])
    assert_select '#permission-form input[type=checkbox]', Permission::FEATURES.sum { |_, actions| actions.size }
    assert_select '.permission-cell.changed', 0
    save(checked_boxes.except('account', 'counsel').merge('user' => %w[read], 'product' => %w[read update]), role_id: @roles['sub_operator'])
    assert_select '.permission-cell.changed input', 2 + 4 + 3 + 2

    counsel = Counsel.create!(branch: @branch, user: @member, registered_date: Date.current, counsel_content_attributes: { content: 'c' })
    product = Product.create!(branch: @branch, title: '물', price: 1)
    log_in @staff
    get admin_user_path(@member)
    assert_response :success
    assert_select '.person-tabs a', { text: /정산/, count: 0 }
    assert_select '#user_accounts_card, #user_info_card .card-tools', 0
    assert_select '#main-menu .menu-list > li > a', { text: /상담/, count: 0 }
    [admin_home_accounts_path(@member), admin_accounts_path, admin_counsels_path, admin_counsels_path(format: :xlsx), admin_counsel_path(counsel), new_admin_user_path, edit_admin_user_path(@member),
     new_admin_product_path].each { |path| assert_forbidden { get path } }
    assert_forbidden { patch admin_user_path(@member), params: { user: { name: 'x' } } }
    assert_forbidden { patch field_admin_user_path(@member), params: { field: 'name', value: 'x' } }
    assert_forbidden { delete admin_user_path(@member) }
    assert_forbidden { patch change_manager_admin_counsel_path(counsel), params: { manager_id: '' } }
    assert_forbidden { delete admin_product_path(product) }
    assert_equal ['김회원', true], [@member.reload.name, @member.enable]
    get admin_products_path
    assert_response :success
    patch admin_product_path(product), params: { product: { title: '생수', price: 1 } }
    assert_equal '생수', product.reload.title

    log_in @boss
    delete admin_permissions_path(role_id: @roles['sub_operator'])
    assert_equal 0, Permission.count
    log_in @staff
    get admin_counsels_path
    assert_response :success
  end

  test 'one employee differs from the role, until the role changes' do
    reader = create_admin(@branch, email: 'reader@example.com', role: 'reader')
    get admin_permissions_path(by: 'employee')
    assert_select '#employee_id option', 2
    get admin_permissions_path(employee_id: reader.admin)
    save(checked_boxes.merge('check_in' => %w[read create]).except('message'), employee_id: reader.admin)
    assert_equal [reader.admin], Permission.all.map(&:subject).uniq

    log_in reader
    assert_difference('CheckIn.count', 1) { post admin_check_ins_path, params: { check_in: { user_id: @member.id, in_time: '10:00' } } }
    assert_forbidden { get admin_messages_path }
    assert_forbidden { get new_admin_counsel_path }
    log_in create_admin(@branch, email: 'reader2@example.com', role: 'reader')
    get admin_messages_path
    assert_response :success

    assert Admin.find(reader.admin.id).save_employee({ role_id: @roles['operator'].id }, editor: @boss.admin)
    assert_equal 0, Permission.count
  end

  test 'without view nothing else is allowed, and the first screen is one that can be opened' do
    save({ 'user' => %w[create update], 'enroll' => %w[create], 'reservation' => %w[read], 'bad' => %w[read], 'group' => %w[read hack] }, role_id: @roles['sub_operator'])
    allowed = Permission.of(@roles['sub_operator'], @branch.company_id).filter_map { |feature, actions| [feature, actions.select { |_, on| on }.keys] if actions.any? { |_, on| on } }.to_h
    assert_equal({ 'reservation' => %w[read], 'group' => %w[read] }, allowed)
    log_in @staff
    get admin_root_path
    assert_redirected_to(@branch.use_groups? ? admin_groups_path : admin_reservations_path)
    follow_redirect!
    assert_response :success

    log_in @boss
    save({}, role_id: @roles['sub_operator'])
    log_in @staff
    assert_forbidden { get admin_root_path }
  end

  test 'a company adds, uses and deletes its own role' do
    post admin_roles_path, params: { role: { title: '인포', role: 'reader', company_id: 0 } }
    role = Role.find_by!(title: '인포')
    assert_equal @branch.company_id, role.company_id
    assert_redirected_to admin_permissions_path(role_id: role)
    [{ title: '' , role: 'reader' }, { title: '인포', role: 'reader' }, { title: '사장', role: 'super_administrator' }, { title: 'x', role: 'zz' }].each do |bad|
      assert_no_difference('Role.count') { post admin_roles_path, params: { role: bad } }
      assert_response :unprocessable_entity
    end
    patch admin_role_path(role), params: { role: { title: '안내' } }
    get admin_roles_path
    assert_select '#roles tbody tr', /안내.*추가한 역할.*알바생.*0명/m
    get admin_roles_path(list_type: 'module')
    assert_select '#roles .tile-card', /추가한 역할.*안내.*알바생.*0명.*권한관리.*수정.*삭제/m
    get admin_roles_path(list_type: 'list')
    get new_admin_employee_path
    assert_select '#admin_role_id option', '안내'

    @staff.admin.role_admin.update!(role: role)
    save({ 'notice' => %w[read create] }, role_id: role)
    log_in @staff
    get new_admin_notice_path
    assert_response :success
    assert_forbidden { get admin_courses_path }

    log_in @boss
    delete admin_role_path(role)
    assert Role.exists?(role.id)
    @staff.admin.update!(enable: false)
    delete admin_role_path(role)
    assert_not Role.exists?(role.id)
    assert_equal [@roles['reader'].id, 0], [RoleAdmin.find_by(admin: @staff.admin).role_id, Permission.count]
  end

  test 'companies do not see or change each other, and default roles stay' do
    other = create_branch('b2')
    theirs = Role.create!(title: '남의역할', role: 'reader', company: other.company)
    stranger = create_admin(other, email: 'other@example.com', role: 'sub_operator')
    save({ 'notice' => %w[read] }, role_id: @roles['sub_operator'])
    assert AdminAbility.new(stranger.admin).can?(:read, Counsel)
    get admin_roles_path
    assert_no_match '남의역할', response.body
    get new_admin_employee_path
    assert_no_match '남의역할', response.body
    [theirs, @roles['reader']].each do |role|
      get edit_admin_role_path(role)
      assert_response :not_found
      patch admin_role_path(role), params: { role: { title: 'x' } }
      assert_response :not_found
      delete admin_role_path(role)
      assert_response :not_found
    end
    [{ role_id: theirs }, { role_id: @roles['super_administrator'] }, { employee_id: stranger.admin }, { employee_id: @boss.admin }, {}].each do |subject|
      assert_no_difference('Permission.count') { patch admin_permissions_path(subject), params: { permissions: {} } }
      assert_response :not_found, subject.inspect
    end
    employee = Admin.find(@staff.admin.id)
    assert_not employee.save_employee({ role_id: theirs.id }, editor: @boss.admin)
  end

  test 'only the super administrator opens the screens' do
    Role::RANKS.drop(1).each do |role|
      log_in create_admin(@branch, email: "#{role}2@example.com", role: role)
      [admin_roles_path, new_admin_role_path, admin_permissions_path].each { |path| assert_forbidden { get path } }
      assert_forbidden { post admin_roles_path, params: { role: { title: 'x', role: 'reader' } } }
      assert_forbidden { patch admin_permissions_path(role_id: @roles['reader']), params: { permissions: { user: %w[read] } } }
    end
  end

  # 새 동작을 만들고 AdminAbility::ACTIONS 에 넣지 않으면 권한으로 막을 수 없다.
  test 'every admin action belongs to a permission' do
    known = AdminAbility::ACTIONS.values.flatten + %i[index show new edit]
    models = (AdminAbility::MODELS.values + AdminAbility::PARTS.values).flatten
    unknown = Rails.application.routes.routes.filter_map do |route|
      controller = route.defaults[:controller].to_s
      next unless controller.start_with?('admin/') && models.include?(controller.delete_prefix('admin/').classify)

      "#{controller}##{route.defaults[:action]}" unless known.include?(route.defaults[:action].to_sym)
    end
    assert_empty unknown.uniq
    assert_equal Permission::FEATURES.keys.sort, AdminAbility::MODELS.keys.sort
  end

  private

  def log_in(user)
    delete destroy_user_session_path
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end

  def save(permissions, **subject)
    patch admin_permissions_path(subject), params: { permissions: permissions }
    assert_redirected_to admin_permissions_path(subject)
    follow_redirect!
  end

  def checked_boxes
    css_select('#permission-form input[type=checkbox][checked]').group_by { |box| box['name'][/\[(\w+)\]/, 1] }.transform_values { |boxes| boxes.map { |box| box['value'] } }
  end

  def assert_forbidden
    yield
    assert_response :forbidden, "#{request.method} #{request.fullpath}"
  end
end
