require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminLockerRentalsSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'rent, move, finish with refund and breakdown from the board' do
    branch = create_branch('b1')
    create_sales_masters
    locker = create_locker(branch, quantity: 12)
    create_locker(branch, title: '남자락커', price: 5_000, quantity: 3)
    User.create!(branch: branch, name: '김회원', phone: '01011112222')
    user = create_admin(branch)
    LockerBreakdown.create!(locker: locker, no: 7, description: '문 고장')

    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_locker_rentals_path
    # 밝은 모드에서도 상태 버튼의 글씨가 버튼 색에 묻히지 않는다.
    execute_script("localStorage.setItem('theme', 'light')")
    visit admin_locker_rentals_path
    assert_selector 'html[data-bs-theme=light]'
    colors = all('#locker_status a.btn').map { |a| a.style('color')['color'].delete(' ').sub('rgba', 'rgb').sub(',1)', ')') }
    assert_equal({ 'rgb(255,255,255)' => 3, 'rgb(0,0,0)' => 1 }, colors.tally)
    shot 'locker_light'
    # 주소의 번호로 바로 갈 때 위에 붙은 머리글에 가리지 않는다.
    current_window.resize_to(1000, 500)
    visit admin_locker_rentals_path(anchor: 'locker-9')
    assert_equal true, evaluate_script("document.querySelector('#locker-9').getBoundingClientRect().top >= document.querySelector('#admin-header').getBoundingClientRect().bottom")
    current_window.resize_to(1400, 1400)
    visit admin_locker_rentals_path
    find('#locker-2 a').click
    click_link '대여', exact: true
    assert_selector '.form-submit [type=submit][disabled]'
    assert_equal %w[여자락커 2], all('article:not(#order_account) .picked-text').map(&:text)
    assert has_no_select?('locker_rental_locker_id')
    assert has_no_select?('locker_rental_no')
    assert_no_field 'locker_rental_content'
    shot 'locker_form_memo_closed'
    find('#sale_memo button').click
    fill_in 'locker_rental_content', with: '남아야 하는 메모'
    fill_in 'search_word', with: '김회'
    click_button '검색'
    assert_selector '#user_select_list a', count: 1
    shot 'locker_form_search'
    find('#user_select_list a', text: '김회원').click
    assert_selector '#user_info #user_name', text: '김회원'
    assert_selector '.form-submit [type=submit]:not([disabled])'
    click_link 'change_user'
    assert_selector '.form-submit [type=submit][disabled]'
    find('#user_select_list a', text: '김회원').click
    assert_selector '#user_info #user_name', text: '김회원'
    assert_field 'locker_rental_content', with: '남아야 하는 메모'

    set_date 'locker_rental_start_date', '2026-01-31'
    assert_field 'locker_rental_end_date', with: '2026-02-27'
    set_date 'locker_rental_start_date', Date.current.iso8601
    fill_in 'locker_rental_quantity', with: 3
    find('#dc_rate').click
    assert_field 'locker_rental_end_date', with: (Date.current.months_since(3) - 1).iso8601
    assert_field 'locker_rental_price', with: '30000'
    fill_in 'dc_rate', with: 10
    assert_field 'locker_rental_price', with: '27000'
    select '혼합', from: 'payment_method'
    fill_in 'mix_cash', with: 7000
    assert_field 'mix_card', with: '20000'
    shot 'locker_form'
    find('.form-submit [type=submit]').click
    assert_selector '#locker-2[data-status=using]', text: '김회원'
    assert_selector '#selected_locker', text: '27,000'
    shot 'locker_board'
    assert page.evaluate_script('document.documentElement.scrollWidth <= document.documentElement.clientWidth')

    # 목록형은 목록만 나오고, 줄마다 있는 버튼으로 같은 일을 한다.
    click_link '목록형'
    assert_selector '#locker_list #locker-2', text: '김회원'
    assert_no_selector '#selected_locker'
    shot 'locker_list'
    within('#locker-5') { click_link '고장등록' }
    in_modal do
      fill_in '설명', with: '손잡이'
      find('.modal-footer [type=submit]').click
    end
    assert_selector '#locker_list #locker-5[data-status=breakdown]', text: '손잡이'
    within('#locker-5') { click_button '고장해제' }
    assert_selector '#locker_list #locker-5[data-status=await]'
    click_link '타일형'
    find('#locker-2 a').click
    assert_selector '#selected_locker', text: '27,000'

    within('#locker_buttons') { click_link '이동' }
    in_modal do
      select '남자락커', from: 'move_locker_id'
      assert_no_selector '#move_no option[value="4"]'
      select '3', from: 'move_no'
      find('.modal-footer [type=submit]').click
    end
    assert_selector '#locker-3[data-status=using]', text: '김회원'

    within('#locker_buttons') { click_link '종료' }
    in_modal do
      # 종료일은 글자로 보이고, 누르면 날짜 칸으로 바뀐다.
      assert_no_field 'finish_end_date'
      button = find('#finish_end_date_button', text: '(오늘)')
      assert_equal 'rgba(0, 0, 0, 0)', button.style('border-top-color')['border-top-color']
      button.hover
      assert_equal 'pointer', button.style('cursor')['cursor']
      sleep 0.3
      assert_equal '1', button.find('.material-icons').style('opacity')['opacity']
      shot 'locker_finish_hover'
      button.click
      assert_field 'finish_end_date', with: Date.current.iso8601, focused: true
      assert_no_selector '#finish_end_date_button'
      check '환불입력'
      choose '계산환불'
      choose '전액환불'
      assert_field 'refund_price', with: '27000'
      shot 'locker_finish'
      find('.modal-footer [type=submit]').click
    end
    assert_selector '#locker-3[data-status=await]'
    assert_equal 27_000, Account.where(account_category_id: Account::REFUND).sum(:account)

    within('#locker_buttons') { click_link '고장등록' }
    in_modal do
      fill_in '설명', with: '열쇠 분실'
      find('.modal-footer [type=submit]').click
    end
    assert_selector '#locker-3[data-status=breakdown]', text: '열쇠 분실'
    click_button '고장해제'
    assert_selector '#locker-3[data-status=await]'
  end

  test 'x turns the picked locker and number back into selects' do
    branch = create_branch('b1')
    create_sales_masters
    women = create_locker(branch)
    create_locker(branch, title: '남자락커', price: 7_000, quantity: 1)
    user = create_admin(branch)
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit new_admin_locker_rental_path(locker_id: women.id, no: 2)
    click_button '락커 다시 선택'
    assert has_select?('locker_rental_locker_id', selected: '여자락커')
    assert_equal ['2'], all('article:not(#order_account) .picked-text').map(&:text)
    # 남자락커에는 2번이 없으므로 번호도 다시 골라야 한다.
    select '남자락커', from: 'locker_rental_locker_id'
    assert_no_selector 'article:not(#order_account) .picked-text'
    assert has_select?('locker_rental_no', selected: '선택하세요')
    assert_field 'locker_rental_price', with: '7000'

    visit new_admin_locker_rental_path(locker_id: women.id, no: 2)
    click_button '락커번호 다시 선택'
    select '4', from: 'locker_rental_no'
    assert_equal ['여자락커'], all('article:not(#order_account) .picked-text').map(&:text)
  end

  test 'choosing how many to see reloads the board and keeps the picked locker in view' do
    branch = create_branch('b1')
    user = create_admin(branch)
    create_locker(branch, quantity: 30)
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_locker_rentals_path
    assert_selector '.locker-board article', count: 30
    assert_no_selector '#per_page'
    shot 'per_page_tiles'
    find('#locker-20 a').click
    assert_selector '#selected_locker .badge', text: '20'
    click_link '목록형'
    assert_selector '#locker_list tbody tr', count: 12
    assert_selector '#locker-20'
    select '6개씩 보기', from: 'per_page'
    assert_selector '#locker_list tbody tr', count: 6
    assert_selector '#locker-20'
    find('.pagination a', text: '1', exact_text: true).click
    assert_selector '#locker-1'
    select '24개씩 보기', from: 'per_page'
    assert_selector '#locker_list tbody tr', count: 24
    shot 'per_page_list'
    { admin_counsels_path => 'counsels', admin_searches_path => 'searches', admin_orders_path => 'orders', admin_courses_path => 'courses', admin_roles_path => 'roles' }.each do |path, name|
      visit path
      assert_selector '#per_page'
      shot "pp_#{name}"
    end
    current_window.resize_to(420, 900)
    visit admin_locker_rentals_path(list_type: 'list')
    assert_equal true, evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')
    assert_selector '#locker_list tbody tr', count: 24
    shot 'per_page_mobile'
  end

  private

  # 열리는 애니메이션이 끝난 뒤에 조작한다.
  def in_modal(&block)
    assert_selector '#myModal.show'
    sleep 0.4
    within('#myModal', &block)
  end

  def set_date(id, value)
    page.execute_script("const e = document.getElementById(arguments[0]); e.value = arguments[1]; e.dispatchEvent(new Event('change', { bubbles: true }))", id, value)
  end

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
