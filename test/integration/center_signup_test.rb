require 'test_helper'
require 'test_helpers/admin_setup'

# 운영자의 무료 가입과, 가입한 사람이 다른 센터의 자료를 볼 수 없는지 본다.
class CenterSignupTest < ActionDispatch::IntegrationTest
  include AdminSetup

  FORM = { center: '새헬스', name: '김대표', email: 'Owner@example.com', password: PASSWORD }.freeze

  setup do
    create_sales_masters
    ServiceLevel.find_or_create_by!(id: ServiceLevel::FREE_ID) { |level| level.title = 'free' }
    Role.find_or_create_by!(role: 'super_administrator') { |role| role.title = '최고관리자' }
  end

  test 'signing up opens a free center and goes to the admin screen' do
    get new_user_registration_path
    assert_select 'input[name="user[center]"][required]'
    assert_difference(%w[Company.count Branch.count Admin.count User.count], 1) { sign_up }
    assert_redirected_to admin_root_path
    follow_redirect!
    assert_response :success
    assert_select '.menu-company', '새헬스'
    user = User.find_by!(email: 'owner@example.com')
    assert_equal ServiceLevel::FREE_ID, user.branch.company.service_level_id
    assert user.admin.role?(:super_administrator)
    [admin_company_path, admin_branches_path, new_admin_user_path, admin_enrolls_path, admin_locker_rentals_path, admin_reservations_path,
     admin_courses_path, admin_messages_path, admin_counsels_path, admin_employees_path].each { |path| get(path) && assert_response(:success, path) }

    delete destroy_user_session_path
    post user_session_path, params: { user: { email: 'owner@example.com', password: PASSWORD } }
    assert_redirected_to admin_root_path
  end

  test 'nothing is created when the form is wrong' do
    create_admin(create_branch('b1'), email: 'taken@example.com')
    [{ center: '' }, { name: '' }, { email: '' }, { email: 'bad' }, { email: 'taken@example.com' }, { password: '' }, { password: 'a1' }].each do |wrong|
      assert_no_difference(%w[Company.count Branch.count Admin.count User.count Session.count]) { sign_up(**wrong) }
      assert_response :unprocessable_entity, wrong.to_s
      assert_select '#error_explanation li', { minimum: 1 }, wrong.to_s
    end
  end

  test 'extra parameters cannot pick a branch or a plan' do
    other = create_branch('b1')
    sign_up(branch_id: other.id, service_level_id: 3)
    user = User.find_by!(email: 'owner@example.com')
    assert_not_equal other.id, user.branch_id
    assert_equal ServiceLevel::FREE_ID, user.branch.company.service_level_id
  end

  test 'a paid plan is requested at sign up and applied after approval' do
    { 'special' => 2, 'premium' => 3 }.each do |plan, id|
      ServiceLevel.find_or_create_by!(id: id) { |level| level.title = plan }
      get new_user_registration_path(plan: plan)
      assert_select '#user_plan option[selected][value=?]', plan
      sign_up(plan: plan, email: "#{plan}@example.com")
      assert_redirected_to admin_root_path
      assert_match(/#{plan} 신청/i, flash[:notice])
      company = User.find_by!(email: "#{plan}@example.com").branch.company
      assert_equal [ServiceLevel::FREE_ID, id], [company.service_level_id, company.requested_service_level_id]
      get admin_company_path
      assert_select '.company-plan.free'
      assert_select '.alert-info', /#{plan}/i

      assert company.approve_requested_plan
      assert_equal [id, nil], [company.reload.service_level_id, company.requested_service_level_id]
      assert_not company.approve_requested_plan
      get admin_company_path
      assert_select ".company-plan.#{plan}"
      assert_select '.alert-info', 0
      delete destroy_user_session_path
    end
  end

  test 'an unknown plan falls back to free on the form and is refused when sent' do
    get new_user_registration_path(plan: 'gold')
    assert_select '#user_plan option[selected][value=free]'
    assert_no_difference('Company.count') { sign_up(plan: 'gold') }
    assert_response :unprocessable_entity
  end

  test 'a new center cannot reach the records of another center' do
    other = create_branch('b1')
    staff = create_admin(other)
    member = User.create!(branch: other, name: '남의회원', phone: '01099998888')
    product = Product.create!(branch: other, title: '남의상품', price: 1000)
    order = Order.create!(branch: other, user: member, total_price: 0, total_discount: 0, total_payment: 0, order_products_attributes: [{ product_id: product.id, price: 0, quantity: 1 }])
    account = Account.create!(branch: other, user: member, account_category_id: Account::PURCHASE, transaction_date: Date.current)
    notice = Notice.create!(branch: other, title: '남의공지', notice_content_attributes: { content: 'x' })
    temp = TempUser.create!(branch: other, name: '남의상담', phone: '01077776666')
    memo = AdminContent.create!(admin: staff.admin, content: '남의메모')
    sign_up

    [admin_user_path(member), edit_admin_user_path(member), admin_user_path(member, format: :json), admin_order_path(order), admin_account_path(account),
     admin_notice_path(notice), admin_temp_user_path(temp), admin_employee_path(staff.admin), admin_product_path(product), admin_branch_path(other),
     "/admin/admin_contents/#{memo.id}", new_admin_product_content_path(product_id: product.id)].each do |path|
      get path
      assert_response :not_found, path
    end
    patch admin_user_path(member), params: { user: { name: '바뀜' } }
    assert_response :not_found
    delete admin_notice_path(notice)
    assert_response :not_found
    delete admin_account_path(account)
    assert_response :not_found
    post create_b64_admin_user_pictures_path, params: { user_id: member.id, data_image: 'x' }
    assert_response :not_found
    post '/admin/admin_contents', params: { admin_content: { admin_id: staff.admin.id, content: 'x' } }
    assert_response :not_found
    post admin_users_path, params: { user: { name: '내회원', user_fc_attributes: { admin_id: staff.admin.id } } }
    assert_response :not_found
    assert_equal '남의회원', member.reload.name
    assert Notice.exists?(notice.id) && Account.exists?(account.id)
  end

  test 'a free center cannot change the lists every company shares' do
    job = Job.create!(title: '공용')
    sign_up
    [-> { get admin_jobs_path }, -> { delete admin_job_path(job) }, -> { post admin_visit_routes_path, params: { visit_route: { title: 'x' } } }].each do |request|
      request.call
      assert_response :forbidden
    end
    assert Job.exists?(job.id)
    get admin_root_path
    assert_select %(a[href="#{admin_branches_path}"])
    assert_select %(a[href="#{admin_jobs_path}"]), 0
  end

  private

  def sign_up(**changes) = post(user_registration_path, params: { user: FORM.merge(changes) })
end
