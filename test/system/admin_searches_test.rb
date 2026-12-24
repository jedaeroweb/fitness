require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminSearchesSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'shows the fields that fit the chosen conditions' do
    branch = create_branch('b1')
    create_sales_masters
    user = create_admin(branch)
    create_locker(branch)
    course = Course.create!(product: Product.create!(branch: branch, title: '헬스정기권 3달', price: 10_000))
    fc = Admin.create!(branch: branch, name: '김도현', is_fc: true)
    %w[박서준 최유리 정민호 강다은].each_with_index do |name, i|
      member = User.create!(branch: branch, name: name, phone: "0100000100#{i}", gender: i.even?, birthday: Date.new(1985 + i * 3, 5, 5))
      UserFc.create!(user: member, admin: fc) if i.even?
      next if i == 3

      Enroll.new(user_id: member.id, course_id: course.id, quantity: 3, start_date: Date.current - 40 * i, end_date: Date.current - 40 * i + 60, price: 90_000, transaction_date: Date.current).save_sale(branch.id)
    end
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_searches_path
    assert_selector '#search_list tbody tr', count: 4
    assert_no_field 's_start_date'
    assert_no_field 's_reference_date'
    shot 'se_default'
    select '여자락커', from: 's_locker'
    assert_field 's_reference_date'
    assert_select 's_rent_option'
    select '재등록', from: 's_status'
    assert_no_field 's_reference_date'
    choose '1달'
    assert_field 's_end_date', with: Date.current.iso8601
    select '무료회원', from: 's_user_type'
    assert_no_select 's_payment'
    shot 'se_status'
    within('#search_default_form') { click_button '검색' }
    assert_text '검색 기능은 아직 준비 중입니다'
    assert_select 's_status', selected: '재등록'
    assert_no_match 'reference_date', current_url

    click_link '항목별 검색'
    assert_field 's_search_word'
    select '생일', from: 's_search_field'
    assert_no_field 's_search_word'
    choose '월별검색'
    assert_select 'birthday_month'
    assert_no_field 'start_birthday'
    shot 'se_birthday'

    # 탭과 접은 상태는 기억한다.
    visit admin_searches_path
    assert_field 's_search_word'
    wait_for_stimulus '#search_form'
    find('#search_form .card-header').click
    assert_no_field 's_search_word'
    visit admin_searches_path
    assert_no_field 's_search_word'
    find('#search_list tbody tr', text: '박서준').find('td:nth-child(2)').click
    assert_current_path admin_user_path(User.find_by!(name: '박서준'))
    current_window.resize_to(420, 1200)
    visit admin_searches_path
    assert_equal true, evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')
    shot 'se_mobile'
  end

  private

  # 새로 연 화면은 스크립트가 연결되기 전에 눌러도 반응하지 않는다.
  def wait_for_stimulus(selector)
    Timeout.timeout(5) do
      sleep 0.05 until evaluate_script("!!window.Stimulus?.controllers.some(c => c.element.matches('#{selector}'))")
    end
  end

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
