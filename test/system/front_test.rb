require 'application_system_test_case'
require 'test_helpers/admin_setup'

class FrontSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'landing, theme, language, login and member home' do
    branch = create_branch('b1')
    user = create_admin(branch)
    create_sales_masters
    course = Course.create!(product: Product.create!(branch: branch, title: '헬스 1달', price: 10_000))
    assert Enroll.new(user_id: user.id, course_id: course.id, quantity: 1, start_date: Date.current, end_date: Date.current + 29, price: 10_000, payment_method: 'card', transaction_date: Date.current).save_sale(branch.id)
    Admin.create!(branch: branch, name: '박강사', is_trainer: true)

    visit root_path
    execute_script("localStorage.setItem('theme', 'light')")
    visit root_path
    shot 'landing'
    assert_selector '.plans .selected', count: 1
    assert_selector '.plans .plan-free.selected .btn-primary'
    %w[premium special].each do |plan|
      find(".plan-#{plan} .price").click
      assert_selector ".plans .plan-#{plan}.selected .btn-primary"
      assert_selector '.plans .selected', count: 1
      assert_selector '.plans .btn-primary', count: 1
      assert_current_path root_path
    end
    sleep 0.3 # 색이 다 바뀐 뒤에 찍는다.
    shot 'plan_special'
    click_link 'Special 신청하고 시작하기'
    assert_selector '#user_plan'
    assert_equal 'special', find('#user_plan').value
    shot 'signup'
    visit root_path
    find('[data-theme-toggle]').click
    assert_selector 'html[data-bs-theme=dark]'
    shot 'landing_dark'
    visit new_user_session_path
    assert_selector 'html[data-bs-theme=dark]'
    find('[data-theme-toggle]').click
    find('.language-switcher button').click
    within('.language-menu') { click_link 'English' }
    assert_selector 'h1', text: 'Log in'
    find('.language-switcher button').click
    shot 'login_en'
    within('.language-menu') { click_link '한국어' }
    assert_selector 'h1', text: '로그인'
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('#sl_login_form [type=submit]').click
    assert_selector '#admin-header' # 로그인이 끝날 때까지 기다린다.

    visit root_path
    assert_selector '.item-list', text: '헬스 1달'
    shot 'home'
    visit trainers_path
    shot 'trainers'
    [root_path, edit_user_registration_path].each do |path|
      current_window.resize_to(420, 900)
      visit path
      assert evaluate_script('document.documentElement.scrollWidth <= document.documentElement.clientWidth'), path
      shot "mobile_#{path == root_path ? 'home' : 'edit'}"
    end
    find('.navbar-toggler').click
    click_button '로그아웃'
    assert_selector 'h1', text: '로그인'
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/front_#{name}.png") if ENV['SHOT_DIR']
  end
end
