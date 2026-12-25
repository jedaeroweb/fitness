require 'test_helper'
require 'test_helpers/admin_setup'

class AdminSearchesTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    create_sales_masters
    user = create_admin(@branch)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
    @kim = User.create!(branch: @branch, name: '김하나', phone: '01012345678', gender: false)
    @course = Course.create!(product: Product.create!(branch: @branch, title: '헬스', price: 10_000, product_category: ProductCategory.create!(branch: @branch, title: '운동')))
  end

  test 'the free level has neither the tab nor the page' do
    [[1, false], [2, true], [3, true]].each do |id, shown|
      @branch.company.update!(service_level: ServiceLevel.create!(id: id, title: "level#{id}"))
      get admin_root_path
      assert_response :success
      assert_select "#admin-header .section-tab[href='#{admin_searches_path}']", shown ? 1 : 0
      get admin_searches_path
      assert_response shown ? :success : :forbidden, id
    end
  end

  test 'lists every member of the branch with the main sale' do
    fc = Admin.create!(branch: @branch, name: '박상담', is_fc: true)
    UserFc.create!(user: @kim, admin: fc)
    User.create!(branch: create_branch('b2'), name: '타지점')
    User.create!(branch: @branch, name: '탈퇴', enable: false)
    enroll(@kim, -90, -60, 5_000)
    enroll(@kim, 10, 40, 6_000)
    get admin_searches_path
    assert_response :success
    assert_equal %w[김하나], names
    assert_select '#search_count', '1명'
    assert_select '.translation_missing', 0
    assert_match(/헬스\s*예약.*₩?6,000/m, row(@kim))
    assert_select 'small svg.gender-icon.female', 1
    # 종료일이 더 중요하므로 크게 보여준다.
    assert_select '#search_list td strong', (Date.current + 40).to_s
    assert_select '#search_list td small', "#{Date.current + 10} ~"

    enroll(@kim, -5, 25, 7_000)
    locker = create_locker(@branch)
    lee = User.create!(branch: @branch, name: '이두리')
    [@kim, lee].each_with_index do |user, i|
      assert LockerRental.new(user_id: user.id, locker: locker, no: i + 1, quantity: 1, start_date: Date.current, end_date: Date.current + 30, price: 8_000, transaction_date: Date.current).save_sale(@branch.id)
    end
    User.create!(branch: @branch, name: '무이용')
    get admin_searches_path
    assert_match(/헬스\s*수강중\s*외 2건 이용 중.*1개월.*박상담.*7,000/m, row(@kim))
    assert_match(/여자락커 2번\s*사용.*8,000/m, row(lee))
    assert_match(/이용 내역 없음/, row(User.find_by!(name: '무이용')))
  end

  test 'pages the members without extra queries per member' do
    40.times { |i| User.create!(branch: @branch, name: "회원#{i}") }
    few = count_queries { get admin_searches_path(page: 2, per_page: 24) }
    User.where(branch: @branch).limit(25).each { |user| enroll(user, -5, 25, 1_000) }
    get admin_searches_path(per_page: 24)
    assert_equal 24, names.size
    assert_operator count_queries { get admin_searches_path }, :<=, few + 10
    get admin_searches_path(page: 2)
    assert_equal 17, names.size
  end

  test 'says that searching is not ready but keeps what was chosen' do
    get admin_searches_path
    assert_select '#search_not_ready', 0
    assert_select '#s_course optgroup[label=운동] option', '헬스'
    get admin_searches_path(search_type: 'default', course_id: @course.id, search_status: 'renew', start_date: '2026-12-01', search_word: '없음')
    assert_response :success
    assert_select '#search_not_ready'
    assert_equal 1, names.size
    assert_select '#s_course option[selected]', '헬스'
    assert_select '#s_status option[selected]', '재등록'
    assert_select '#s_start_date[value="2026-12-01"]'
    get admin_searches_path(search_field: 'birthday', birthday_search_type: 'month', birthday_month: 3)
    assert_select '#birthday_month option[selected]', '3월'
  end

  private

  def count_queries(&)
    count = 0
    ActiveSupport::Notifications.subscribed(->(*) { count += 1 }, 'sql.active_record', &)
    count
  end

  def names
    css_select('#search_list tbody td:first-child a').map { |a| a.text.strip }
  end

  def row(user)
    css_select('#search_list tbody tr').find { |tr| tr.at_css("a[href='#{admin_user_path(user)}']") }.text
  end

  def enroll(user, from, to, price)
    record = Enroll.new(user_id: user.id, course_id: @course.id, quantity: 1, start_date: Date.current + from, end_date: Date.current + to, price: price, transaction_date: Date.current)
    assert record.save_sale(@branch.id), record.errors.full_messages.inspect
  end
end
