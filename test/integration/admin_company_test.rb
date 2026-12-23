require 'test_helper'
require 'test_helpers/admin_setup'

class AdminCompanyTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('튼튼헬스')
    @company = @branch.company
    @me = create_admin(@branch)
    log_in @me
  end

  test 'the name and the picture are changed, replaced and removed' do
    get admin_company_path
    assert_select '#show-company .info-list', /튼튼헬스.*1개/m
    get edit_admin_company_path
    assert_select '#company_remove_picture', 0
    assert_select 'form[enctype="multipart/form-data"] input[type=file]', 1
    update title: '새이름', picture: image
    assert_redirected_to admin_company_path
    follow_redirect!
    assert_select '.menu-company', '새이름'
    assert_select '.menu-logo', 1
    first = @company.reload.company_picture

    update title: '새이름', picture: image
    assert_equal 1, CompanyPicture.count
    assert_not_equal first, @company.reload.company_picture
    assert_not File.exist?(first.picture.path)
    update title: '이름만'
    assert_equal ['이름만', 1], [@company.reload.title, CompanyPicture.count]
    get edit_admin_company_path
    assert_select '#company_remove_picture', 1
    update title: '이름만', remove_picture: '1'
    assert_equal 0, CompanyPicture.count
  end

  test 'wrong input changes nothing' do
    update title: '튼튼헬스', picture: image
    bad = Rack::Test::UploadedFile.new(Rails.root.join('Gemfile'), 'text/plain')
    [{ title: '' }, { title: 'x' * 61 }, { title: '바꿈', picture: bad }, { title: '바꿈', picture: 'text' }, { title: '', remove_picture: '1' }].each do |attributes|
      update(**attributes)
      assert_response :unprocessable_entity, attributes.inspect
      assert_select '.alert-danger li', 1
      assert_select '.menu-company', '튼튼헬스'
      assert_no_match(/translation missing/i, response.body)
      assert_equal ['튼튼헬스', 1], [@company.reload.title, CompanyPicture.count]
    end
  end

  test 'the plan is shown with its icon and price' do
    get admin_company_path
    assert_select '.company-plan', 0
    { 1 => ['free', 0, /무료/], 2 => ['special', 30_000, /Special.*30,000/m], 3 => ['premium', 50_000, /Premium.*50,000/m] }.each do |id, (plan, price, text)|
      @company.update!(service_level: ServiceLevel.create!(id: id, title: plan, price: price))
      get admin_company_path
      assert_select ".company-plan.#{plan}", text
      icons = css_select('.company-plan img').map { |img| img['src'] }
      assert_equal (plan == 'free' ? [] : ["/images/plans/#{plan}.svg"]), icons
      icons.each { |src| assert Rails.public_path.join(src.delete_prefix('/')).exist? }
    end
  end

  test 'only super administrators use it' do
    Role::RANKS.drop(1).each do |role|
      @me.admin.role_admin.update!(role: Role.find_or_create_by!(role: role) { |r| r.title = role })
      [admin_company_path, edit_admin_company_path].each do |path|
        get path
        assert_response :forbidden, role
      end
      update title: 'x'
      assert_response :forbidden, role
    end
    assert_equal '튼튼헬스', @company.reload.title
  end

  test 'the tab title has the branch only when the company has two or more' do
    get admin_root_path
    assert_select 'head title', '튼튼헬스'
    second = create_branch('2호점').tap { |branch| branch.update!(company: @company) }
    get admin_root_path
    assert_select 'head title', '튼튼헬스-튼튼헬스'
    @branch.update!(title: '본점')
    get admin_jobs_path
    assert_select 'head title', '튼튼헬스-본점'
    ServiceLevel.create!(id: 2, title: 'special')
    @company.update!(service_level_id: 2)
    patch admin_branch_switch_path, params: { branch_id: second.id }
    get admin_jobs_path
    assert_select 'head title', '튼튼헬스-2호점'
    patch admin_branch_switch_path, params: { branch_id: @branch.id }
    second.soft_delete
    get admin_jobs_path
    assert_select 'head title', '튼튼헬스'
  end

  private

  def update(**attributes)
    patch admin_company_path, params: { company: attributes }
  end

  def image
    Rack::Test::UploadedFile.new(Rails.root.join('public/icon.png'), 'image/png')
  end

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end
end
