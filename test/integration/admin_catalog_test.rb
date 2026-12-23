require 'test_helper'
require 'test_helpers/admin_setup'

# 과목, 락커, 운동복 화면
class AdminCatalogTest < ActionDispatch::IntegrationTest
  include AdminSetup

  TYPES = { course: { lesson_period: 3, period_type_id: 1, order_no: 1 }, locker: { quantity: 30, start_no: 11, order_no: 1 }, sports_wear: { gender: 'false' } }.freeze

  setup do
    @branch = create_branch('b1')
    @category = ProductCategory.create!(branch: @branch, title: '헬스')
    log_in create_admin(@branch)
  end

  test 'each kind is registered, listed, shown, edited and hidden' do
    TYPES.each do |type, fields|
      model = type.to_s.classify.constantize
      list = polymorphic_path([:admin, model])
      get list
      assert_response :success
      assert_select '.catalog-bar .badge', '0개'
      get polymorphic_path([:new, :admin, type])
      assert_response :success
      assert_select '#product_memo_body[hidden]', 1
      assert_select '#main-menu ~ * .translation_missing', 0

      # 아직 상품이 없는 분류도 고를 수 있다.
      assert_select 'select option', text: '헬스'
      product = { title: "#{type} 1", price: 40_000, product_category_id: @category.id, product_content_attributes: { content: "첫 줄\n둘째 줄" } }
      assert_difference(-> { model.count }) { post list, params: { type => { **fields, product_attributes: product } } }
      item = model.last
      assert_redirected_to polymorphic_path([:admin, item])
      follow_redirect!
      assert_select '.info-card h2', /#{type} 1/
      assert_select '.info-list dd', /헬스/
      assert_select '.info-list dd', /첫 줄/
      assert_select '.catalog .translation_missing', 0

      %w[list module].each do |view|
        get list, params: { list_type: view }
        assert_select ".catalog a.catalog-title[href='#{polymorphic_path([:admin, item])}']", { count: 1, text: "#{type} 1" }, "#{type} #{view}"
        assert_select '.catalog', /40,000원/
        assert_select '.catalog .translation_missing', 0
        get list
        assert_select view == 'list' ? '.catalog-table' : '.catalog-cards', 1, '고른 모양을 기억한다'
      end

      get polymorphic_path([:edit, :admin, item])
      assert_select '#product_memo_body:not([hidden]) textarea', /첫 줄/
      patch polymorphic_path([:admin, item]), params: { type => { product_attributes: { title: '바꾼 이름', price: 50_000, product_content_attributes: { content: '' } } } }
      assert_redirected_to polymorphic_path([:admin, item])
      assert_equal ['바꾼 이름', 50_000, nil], [item.reload.title, item.price, item.product.reload.product_content]

      assert_no_difference([-> { model.count }, -> { Product.count }]) { delete polymorphic_path([:admin, item]) }
      assert_redirected_to list
      assert_not item.reload.enable
      get list
      assert_select 'a.catalog-title', 0
      get polymorphic_path([:admin, item])
      assert_response :not_found
    end
  end

  test 'bad input comes back with the reason instead of an error page' do
    TYPES.each do |type, fields|
      model = type.to_s.classify.constantize
      [{ title: '', price: 1 }, { title: 'x', price: '' }, { title: 'x', price: -1 }].each do |product|
        assert_no_difference([-> { model.count }, -> { Product.count }]) do
          post polymorphic_path([:admin, model]), params: { type => { **fields, product_attributes: product } }
        end
        assert_response :unprocessable_entity
        assert_select '#error_explanation li', { minimum: 1 }, "#{type} #{product}"
        assert_select '#error_explanation', { text: /translation|Product/i, count: 0 }
      end
    end
    { course: { order_no: '' }, locker: { order_no: '' } }.each do |type, bad|
      post polymorphic_path([:admin, type.to_s.classify.constantize]), params: { type => { **TYPES[type], **bad, product_attributes: { title: 'x', price: 1 } } }
      assert_response :unprocessable_entity
    end
    post admin_lockers_path, params: { locker: { quantity: 0, start_no: 1, order_no: 1, product_attributes: { title: 'x', price: 1 } } }
    assert_response :unprocessable_entity
    post admin_sports_wears_path, params: { sports_wear: { gender: true, product_attributes: { title: 'x', price: 1, order_no: '' } } }
    assert_response :unprocessable_entity
  end

  test 'the list is searched, filtered by category, ordered and paged within the branch' do
    pt = ProductCategory.create!(branch: @branch, title: 'PT')
    make = ->(title, branch: @branch, category: @category, order_no: 5) { Course.create!(order_no: order_no, product: Product.create!(branch: branch, title: title, price: 1, product_category: category)) }
    13.times { |i| make["정기권#{i}"] }
    first = make['PT 10회', category: pt, order_no: 1]
    other = make['남의 정기권', branch: create_branch('b2'), category: nil]

    get admin_courses_path(list_type: 'list')
    assert_equal 'PT 10회', css_select('a.catalog-title').first.text
    assert_select 'a.catalog-title', 12
    assert_equal ['전체 14', '헬스 13', 'PT 1'], css_select('.catalog-categories a').map { |a| a.text.squish }
    get admin_courses_path(category: pt.id)
    assert_equal ['PT 10회'], css_select('a.catalog-title').map(&:text)
    get admin_courses_path(category: @category.id, search_word: '정기권')
    assert_select ".pagination a[href*='page=2'][href*='category=#{@category.id}'][href*='search_word']"
    get admin_courses_path(search_word: '%')
    assert_select 'a.catalog-title', 0
    assert_select '.catalog a', '검색 지우기'
    get admin_course_path(other)
    assert_response :not_found
    delete admin_course_path(other)
    assert other.reload.enable
    assert first.reload.enable
  end

  test 'a locker in use is not deleted, and finished rentals keep working after deletion' do
    create_sales_masters
    @locker = create_locker(@branch, quantity: 5)
    LockerBreakdown.create!(locker: @locker, no: 5, description: '문 고장')
    member = User.create!(branch: @branch, name: '김회원', phone: '01000005001')
    post admin_locker_rentals_path, params: { locker_rental: { user_id: member.id, locker_id: @locker.id, no: 1, quantity: 1, start_date: Date.current,
                                                                end_date: Date.current + 29, price: 10_000, payment_method: 'card', transaction_date: Date.current } }
    rental = LockerRental.last
    get admin_lockers_path(list_type: 'list')
    assert_select '.catalog-table td', %r{1 / 5\s*고장 1}
    delete admin_locker_path(@locker)
    assert_redirected_to admin_locker_path(@locker)
    follow_redirect!
    assert_select '.alert', /대여 중인 회원이 있어서/
    rental.update!(ended_at: Time.current)
    delete admin_locker_path(@locker)
    assert_redirected_to admin_lockers_path
    assert_equal @locker, rental.reload.locker
    get admin_check_ins_path
    assert_response :success
  end

  test 'the products tab lists every kind and handles plain products itself' do
    course = Course.create!(product: Product.create!(branch: @branch, title: '헬스 1달', price: 1))
    locker = create_locker(@branch)
    hidden = Course.create!(enable: false, product: Product.create!(branch: @branch, title: '숨긴 과목', price: 1))
    other = Product.create!(branch: create_branch('b2'), title: '남의 상품', price: 1)
    get admin_courses_path
    assert_equal %w[과목 락커 운동복 상품], css_select('#admin-header .section-tab').map(&:text)

    assert_difference('Product.count') { post admin_products_path, params: { product: { title: '물', price: 1_000, order_no: 9, product_category_id: @category.id, product_content_attributes: { content: '500ml' } } } }
    water = Product.last
    assert_redirected_to admin_product_path(water)
    follow_redirect!
    assert_select '.info-list dd', /일반 상품/
    assert_select '.info-list dd', /500ml/
    %w[list module].each do |view|
      get admin_products_path(list_type: view)
      links = css_select('a.catalog-title').to_h { |a| [a.text, a['href']] }
      assert_equal({ '헬스 1달' => admin_course_path(course), '여자락커' => admin_locker_path(locker), '물' => admin_product_path(water) }, links)
      assert_select '.catalog .translation_missing', 0
    end
    course.update!(order_no: 20)
    get admin_products_path(list_type: 'list')
    assert_equal [%w[1 여자락커], %w[9 물], ['20', '헬스 1달']], css_select('.catalog-table tbody tr').map { |row| [row.at('td').text.strip, row.at('a.catalog-title').text] }
    get admin_products_path(category: @category.id, search_word: '물')
    assert_select 'a.catalog-title', 1

    get admin_product_path(course.product)
    assert_redirected_to admin_course_path(course)
    get edit_admin_product_path(locker.product)
    assert_redirected_to edit_admin_locker_path(locker)
    [course.product, hidden.product, other].each do |product|
      delete admin_product_path(product)
      assert_response :not_found
      assert product.reload.enable
    end

    get edit_admin_product_path(water)
    assert_select '#product_memo textarea', /500ml/
    patch admin_product_path(water), params: { product: { title: '생수', product_content_attributes: { content: '' } } }
    assert_equal ['생수', nil], [water.reload.title, water.product_content]
    [{ title: '' }, { price: -1 }, { order_no: '' }].each do |bad|
      post admin_products_path, params: { product: { title: 'x', price: 1, order_no: 1, **bad } }
      assert_response :unprocessable_entity
      assert_select '#error_explanation li', 1, bad.inspect
    end
    assert_no_difference('Product.count') { delete admin_product_path(water) }
    assert_not water.reload.enable
    get admin_products_path
    assert_select 'a.catalog-title', 2

    # 직원은 상품을 볼 권한이 없어서 탭도 없다.
    delete destroy_user_session_path
    log_in create_admin(@branch, email: 'staff@example.com', role: 'sub_operator')
    get admin_courses_path
    assert_equal %w[과목 락커 운동복], css_select('#admin-header .section-tab').map(&:text)
    get admin_products_path
    assert_response :forbidden
  end

  test 'a reader only looks' do
    course = Course.create!(product: Product.create!(branch: @branch, title: '헬스', price: 1))
    delete destroy_user_session_path
    log_in create_admin(@branch, email: 'reader@example.com', role: 'reader')
    get admin_courses_path
    assert_select 'a.catalog-title', 1
    assert_select '.card-tools, .catalog-add', 0
    delete admin_course_path(course)
    assert_response :forbidden
    assert course.reload.enable
  end

  private

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end
end
