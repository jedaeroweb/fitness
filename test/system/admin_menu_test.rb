require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminMenuSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'menu opens on click and stays open on its own screens' do
    user = create_admin(create_branch('b1'))
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    assert_no_link I18n.t('admin_menu.jobs')
    find('#setting-menu summary').click
    click_link I18n.t('admin_menu.jobs')
    assert_current_path admin_jobs_path
    assert_selector '#main-menu li.active a', text: I18n.t('admin_menu.jobs')
    page.save_screenshot(ENV['MENU_SHOT']) if ENV['MENU_SHOT']
  end

  test 'the menu slides in on small screens and the header stays usable' do
    user = create_admin(create_branch('b1'))
    current_window.resize_to(420, 900)
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path
    visit admin_check_ins_path
    assert_no_selector '#main-menu', visible: true
    assert_equal true, evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')
    assert_equal true, evaluate_script("(e => e.scrollWidth <= e.clientWidth)(document.querySelector('.section-tabs'))"), '탭이 잘리면 안 된다'
    shot 'la_mobile'
    scroll_to find('#admin-footer')
    shot 'la_mobile_foot'
    find('[aria-controls=main-menu]').click
    assert_selector '#main-menu.show'
    sleep 0.4
    shot 'la_mobile_open'
    within('#main-menu') { click_link '상담' }
    assert_current_path admin_counsels_path
    assert_no_selector '#main-menu.show'
    assert_no_selector '.offcanvas-backdrop'
    go_back
    assert_current_path admin_check_ins_path
    assert_no_selector '.offcanvas-backdrop'

    current_window.resize_to(1400, 900)
    find('[data-theme-toggle]').click if evaluate_script('document.documentElement.dataset.bsTheme') == 'dark'
    assert_selector 'html[data-bs-theme=light]'
    shot 'la_light'
    find('[data-theme-toggle]').click
    find('.footer-lang-toggle').click
    sleep 0.3
    shot 'la_lang'
    click_link 'English'
    assert_selector 'html[lang=en]'
    assert_current_path admin_check_ins_path(locale: 'en')
    find('.footer-lang-toggle').click
    click_link '한국어'
    assert_selector 'html[lang=ko]'
    [admin_jobs_path, admin_visit_routes_path, admin_branches_path, admin_notices_path, admin_counsel_edit_logs_path, admin_courses_path, admin_enrolls_path, admin_messages_path, admin_employees_path].each do |path|
      visit path
      assert_selector '#admin-header'
      assert_equal true, evaluate_script('document.documentElement.scrollWidth <= window.innerWidth'), path
    end
    visit admin_searches_path
    assert_selector 'html[data-bs-theme=dark]'
    shot 'la_dark'
    find('#p_logout').click
    assert_no_selector '#main-menu'
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
