require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminCatalogSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'register, look, switch the view and delete' do
    branch = create_branch('b1')
    user = create_admin(branch)
    category = %w[헬스 PT].map { |title| ProductCategory.create!(branch: branch, title: title) }.first
    [['헬스정기권 1달', 1, 20_000], ['헬스정기권 3달', 3, 40_000], ['헬스정기권 1년', 12, 200_000]].each do |title, period, price|
      Course.create!(lesson_period: period, product: Product.create!(branch: branch, title: title, price: price, product_category: category, product_content: ProductContent.new(content: '운동복, 수건 포함')))
    end
    create_locker(branch, quantity: 30)
    LockerBreakdown.create!(locker: Locker.last, no: 3, description: '문 고장')
    SportsWear.create!(product: Product.create!(branch: branch, title: '운동복 상하의', price: 5_000), gender: false)
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_courses_path
    assert_selector '.catalog-table'
    shot 'cat_list'
    click_link '과목 등록'
    select 'PT', from: '분류'
    fill_in '과목 이름', with: 'PT 10회'
    fill_in '가격', with: 500_000
    assert_no_selector '#product_memo textarea'
    find('#product_memo button').click
    find('#product_memo textarea').set('담당강사 지정')
    shot 'cat_form'
    click_button '등록하기'
    assert_text '담당강사 지정'
    shot 'cat_show'
    click_link '과목 목록'
    execute_script("localStorage.setItem('theme', 'light')")
    find('[aria-label="카드로 보기"]').click
    assert_selector '.catalog-cards .card', count: 4
    visit admin_courses_path
    assert_selector '.catalog-cards .card', count: 4
    shot 'cat_cards'
    within('.catalog-cards .card', text: 'PT 10회') { accept_confirm(/PT 10회/) { find('.danger').click } }
    assert_selector '.catalog-cards .card', count: 3

    visit admin_lockers_path
    shot 'cat_lockers'
    within('#admin-header') { click_link '상품' }
    assert_current_path admin_products_path
    click_link '상품 등록'
    fill_in '상품 이름', with: '생수'
    fill_in '가격', with: 1000
    shot 'cat_product_form'
    click_button '등록하기'
    assert_selector '.info-list', text: '일반 상품'
    click_link '상품 목록'
    assert_selector '.catalog-table tbody tr', count: 6
    shot 'cat_products'
    visit new_admin_sports_wear_path
    shot 'cat_wear_form'
    current_window.resize_to(420, 900)
    [admin_products_path, admin_lockers_path, new_admin_locker_path].each_with_index do |path, i|
      visit path
      assert_equal true, evaluate_script('document.documentElement.scrollWidth <= window.innerWidth'), path
      shot "cat_mobile#{i}"
    end
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
