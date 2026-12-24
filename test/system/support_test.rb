require 'application_system_test_case'

class SupportSystemTest < ApplicationSystemTestCase
  test 'the support menu opens the guide and the questions' do
    current_window.resize_to(1280, 1100)
    visit root_path
    execute_script("localStorage.setItem('theme', 'light')")
    visit root_path
    click_button '고객지원'
    sleep 0.2
    shot 'menu'
    click_link '사용 설명서'
    assert_selector 'h1', text: '사용 설명서'
    shot 'manual'
    click_button '고객지원'
    click_link '자주 묻는 질문'
    find('summary', text: '정말 무료로').click
    assert_text '월 이용료 없이'
    find('summary', text: '설치해야').click
    assert_no_text '월 이용료 없이' # 하나를 열면 다른 것은 닫힌다.
    shot 'faq'
    click_link '문자·자료'
    assert_selector '.faq-list details', count: 5

    current_window.resize_to(420, 900)
    execute_script("localStorage.setItem('theme', 'dark')")
    [root_path, faqs_path, features_path, pricing_path, manual_path].each do |path|
      visit path
      assert evaluate_script('document.documentElement.scrollWidth <= document.documentElement.clientWidth'), path
    end
    assert_no_link '로그인', exact: true
    find('.navbar-toggler').click
    click_button '고객지원'
    assert_link '로그인', exact: true
    sleep 0.4
    shot 'mobile'
    assert evaluate_script("document.querySelector('.site-header .dropdown-menu').getBoundingClientRect().bottom <= document.querySelector('.site-menu > li:last-child').getBoundingClientRect().top"), '펼친 메뉴가 아래 메뉴를 가린다'
    click_link '자주 묻는 질문'
    assert_selector 'h1', text: '자주 묻는 질문'
  end

  test 'the header opens the features and the pricing pages' do
    visit root_path
    execute_script("localStorage.setItem('theme', 'light')")
    visit root_path
    within('.site-header') { click_link '기능' }
    assert_selector 'h1', text: '기능'
    shot 'features'
    click_link '요금 보기'
    assert_selector '.plan-table'
    find('.plan-special .price').click
    assert_selector '.plan-special.selected .btn-primary'
    current_window.resize_to(1400, 3000)
    shot 'pricing'
    current_window.resize_to(420, 3000)
    [features_path, pricing_path].each do |path|
      visit path
      shot "mobile#{path.tr('/', '_')}"
    end
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/support_#{name}.png") if ENV['SHOT_DIR']
  end
end
