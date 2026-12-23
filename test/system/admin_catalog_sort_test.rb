require 'application_system_test_case'
require 'test_helpers/admin_setup'

# 상품 목록에서 끌어서 순서 바꾸기
class AdminCatalogSortSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'items are dragged in the table and the cards, moved by keyboard, and stay there' do
    branch = create_branch('b1')
    user = create_admin(branch)
    %w[가 나 다 라].each { |title| Course.create!(product: Product.create!(branch: branch, title: title, price: 1_000)) }
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_courses_path(list_type: 'list')
    drag '가', '다'
    assert_text '순서를 저장했습니다.'
    assert_order %w[나 다 가 라]
    drag '라', '나'
    assert_order %w[라 나 다 가]
    handle('나').send_keys(:arrow_up)
    assert_order %w[나 라 다 가]

    # 끌다가 Esc 를 누르면 되돌린다.
    page.driver.browser.action.click_and_hold(handle('나').native).move_to(handle('가').native).perform
    assert_selector 'tr.sorting', text: '나'
    shot 'sort_table'
    page.driver.browser.action.send_keys(:escape).release.perform
    assert_no_selector '.sorting'
    assert_equal %w[나 라 다 가], titles

    visit admin_courses_path(list_type: 'module')
    drag '가', '나'
    assert_order %w[가 나 라 다]
    shot 'sort_cards'

    # 사용/미사용 스위치
    find("[aria-label='나 사용 여부']").click
    assert_selector '.enable-switch', text: '미사용', count: 1
    sleep 0.3
    shot 'enable_cards'
    visit admin_courses_path(list_type: 'list')
    assert_selector 'tr', text: '미사용', count: 1
    shot 'enable_table'
    assert_equal %w[1 0.5 1 1], evaluate_script("[...document.querySelectorAll('.title-cell')].map(cell => getComputedStyle(cell).opacity)"), '미사용만 흐리게 나온다'
    find("[aria-label='나 사용 여부']").click
    assert_no_selector '.enable-switch', text: '미사용'
    visit admin_courses_path(list_type: 'module')
    assert_no_selector '.enable-switch', text: '미사용'

    # 저장하지 못하면 알리고 되돌린다.
    Course.joins(:product).find_by(products: { title: '다' }).hide
    drag '가', '다'
    assert_text '순서를 저장하지 못했습니다.'
    assert_equal %w[가 나 라 다], titles

    current_window.resize_to(420, 900)
    visit admin_courses_path(list_type: 'list')
    assert evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')
    touch_drag '라', '가'
    assert_order %w[라 가 나]
    shot 'sort_mobile'
  end

  private

  def titles = all('a.catalog-title').map(&:text)

  # 화면이 바뀌고, 저장이 끝나고, 다시 열어도 그대로인지 본다.
  def assert_order(expected)
    assert_equal expected, titles
    assert_selector '.sort-hint [role=status]', text: /저장했습니다/
    visit current_path
    assert_equal expected, titles
  end

  def handle(title) = find("button[aria-label='#{title} 순서 바꾸기']")

  def drag(from, to)
    target = handle(to).native
    page.driver.browser.action.click_and_hold(handle(from).native).move_to(target, 0, 0).move_by(0, titles.index(from) < titles.index(to) ? 12 : -12).release.perform
  end

  def touch_drag(from, to)
    center = ->(title) { handle(title).native.rect.then { |rect| { x: rect.x + rect.width / 2, y: rect.y + rect.height / 2 - page.evaluate_script('window.scrollY') } } }
    start, finish = center[from], center[to]
    touch = ->(type, points) { page.driver.browser.execute_cdp('Input.dispatchTouchEvent', type: type, touchPoints: points) }
    touch['touchStart', [start]]
    (1..8).each { |step| touch['touchMove', [{ x: start[:x], y: start[:y] + (finish[:y] - 10 - start[:y]) * step / 8.0 }]] }
    touch['touchEnd', []]
  end

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
