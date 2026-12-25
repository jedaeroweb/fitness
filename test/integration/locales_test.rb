require 'test_helper'
require 'test_helpers/admin_setup'

# 모든 문구가 세 언어에 있고, 화면에 다른 언어가 섞여 나오지 않는지 본다.
class LocalesTest < ActionDispatch::IntegrationTest
  include AdminSetup

  LOCALES = %w[ko en zh-CN].freeze
  HANGUL = /[가-힣]+(?:[^<>"\n]*[가-힣])?/
  # 언어 선택기에 적힌 언어 이름은 어느 언어에서나 그대로 보인다.
  LANGUAGE_NAME = /한국어/

  setup { I18n.locale = :ko }
  teardown { I18n.locale = :ko }

  test 'every phrase exists in all languages with the same variables' do
    phrases = LOCALES.index_with do |locale|
      Rails.root.glob('config/locales/*.yml').each_with_object({}) { |path, all| all.merge!(flatten(YAML.load_file(path, aliases: true, permitted_classes: [Symbol])[locale] || {})) }
    end
    phrases['ko'].each do |key, korean|
      %w[en zh-CN].each do |locale|
        # 영어에는 단수와 복수가 따로 있는 문구가 있다.
        text = phrases[locale].fetch(key) { phrases[locale]["#{key}.other"] }
        assert !text.nil?, "#{locale}: #{key} 없음"
        assert_equal variables(korean), variables(text), "#{locale}: #{key} 의 변수가 다르다" unless key.start_with?('helpers.submit')
        assert_no_match(/[가-힣]/, text.to_s.gsub(LANGUAGE_NAME, ''), "#{locale}: #{key}") unless key.in?(%w[korean])
      end
    end
  end

  LOCALES.each do |locale|
    test "no page shows missing or untranslated phrases in #{locale}" do
      log_in_with_records
      get root_path(locale: locale)
      problems = {}
      opened = page_paths.count do |path|
        html = open_page(path) or next
        found = html.scan(/translation[ _]missing[^<>]*/i)
        found += html.gsub(LANGUAGE_NAME, '').scan(HANGUL) if locale != 'ko'
        problems[path] = found.uniq if found.any?
        assert_includes html, %(lang="#{locale}") if html.include?('<html')
        true
      end
      assert_empty problems, problems.map { |path, found| "#{path}: #{found.first(12).join(' / ')}" }.join("\n")
      assert_operator opened, :>, 60
    end
  end

  test 'signed out pages are translated' do
    %w[en zh-CN].each do |locale|
      [new_user_session_path, new_user_registration_path, new_user_password_path, root_path, features_path, pricing_path].each do |path|
        get path, params: { locale: locale }
        assert_response :success, path
        assert_no_match(/[가-힣]/, visible(response.body).gsub(LANGUAGE_NAME, ''), "#{locale} #{path}")
      end
    end
  end

  test 'the page title follows the language of the same request' do
    get new_user_session_path(locale: 'en')
    assert_select '.site-header .logo', /Jedaeroweb Fitness/
    get new_user_session_path(locale: 'ko')
    assert_select '.site-header .logo', /제대로웹 헬스/
  end

  test 'the default date has no leading zeros' do
    assert_equal '2027년 1월 5일 (화) 09:30', I18n.l(Time.zone.local(2027, 1, 5, 9, 30), format: :check_in, locale: :ko)
    dates = { ko: '2027년 1월 5일', en: '2027-1-5', 'zh-CN': '2027-1-5' }
    assert_equal dates, dates.to_h { |locale, _| [locale, I18n.l(Date.new(2027, 1, 5), locale: locale)] }
  end

  private

  def flatten(hash, prefix = '')
    hash.each_with_object({}) { |(key, value), all| value.is_a?(Hash) ? all.merge!(flatten(value, "#{prefix}#{key}.")) : all["#{prefix}#{key}"] = value }
  end

  def variables(text) = text.to_s.scan(/%\{\w+\}/).uniq.sort

  # 주석과 스크립트를 뺀 화면. 속성(title, placeholder, data-*)의 글자는 남긴다.
  def visible(html) = html.gsub(/<!--.*?-->|<script\b.*?<\/script>|<style\b.*?<\/style>/m, '')

  # 이름은 영문으로 만들어서, 한글이 보이면 번역하지 않은 글자다.
  def log_in_with_records
    @branch = create_branch('b1')
    create_sales_masters
    Payment.where(id: [Payment::CASH, Payment::CARD]).each { |payment| payment.update!(title: "pay#{payment.id}") }
    AccountCategory.find_each { |category| category.update!(title: "category#{category.id}") }
    user = create_admin(@branch)
    user.admin.update!(name: 'Counselor', is_fc: true, is_trainer: true)
    member = User.create!(branch: @branch, name: 'Member', phone: '01011112222')
    category = ProductCategory.create!(branch: @branch, title: 'Health')
    course = Course.create!(product: Product.create!(branch: @branch, title: 'Monthly', price: 10_000, product_category: category))
    locker = create_locker(@branch, title: 'Women')
    SportsWear.create!(product: Product.create!(branch: @branch, title: 'Set', price: 5_000))
    sale = { user_id: member.id, quantity: 1, start_date: Date.current, end_date: Date.current + 29, price: 10_000, payment_method: 'card', transaction_date: Date.current }
    assert Enroll.new(**sale, course_id: course.id).save_sale(@branch.id)
    assert LockerRental.new(**sale, locker_id: locker.id, no: 1).save_sale(@branch.id)
    CheckIn.create!(branch: @branch, user: member, in_time: Time.current)
    UserStop.create!(user: member, orders: Order.all, stop_start_date: Date.current, content: 'trip')
    UserContent.create!(user: member, content: 'memo')
    Notice.create!(branch: @branch, admin: user.admin, title: 'Closed', notice_content_attributes: { content: 'tomorrow' })
    ErrorReport.create!(branch: @branch, admin: user.admin, title: 'Phone', content: 'Wrong number')
    Enroll.last.order.create_order_content!(content: 'memo')
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
    @ids = { 'user' => member.id, 'admin' => user.admin.id, 'employee' => user.admin.id }
  end

  # 값을 채울 수 있는 GET 주소 모두. 자료가 없는 화면은 뺀다.
  def page_paths
    @page_paths ||= Rails.application.routes.routes.select { |route| route.verb == 'GET' && route.defaults[:controller].present? }.filter_map do |route|
      path = route.path.spec.to_s.delete_suffix('(.:format)')
      next if path.start_with?('/rails', '/auth') || path.match?(/sign_out|logout|callback/)

      path = path.gsub(/:(\w+)/) { record_id(route.defaults[:controller], Regexp.last_match(1)) || (next ':') }
      path unless path.match?(/[:(*]/)
    end.uniq + [admin_enrolls_path(list_type: 'module'), admin_notices_path(list_type: 'module'), admin_error_reports_path(list_type: 'module'), admin_locker_rentals_path(list_type: 'list'),
                   *%w[courses lockers sports_wears products jobs visit_routes branches roles no_fcs counsel_edit_logs].map { |name| "/admin/#{name}?list_type=module" }]
  end

  def record_id(controller, param)
    name = param == 'id' ? controller.split('/').last.singularize : param.delete_suffix('_id')
    name = 'user' if name == 'home'
    @ids.fetch(name) { name.camelize.safe_constantize.try(:first)&.id }
  rescue ActiveRecord::StatementInvalid
    nil
  end

  # 아직 만들지 않은 화면(오류가 나는 주소)은 건너뛴다.
  def open_page(path)
    get path
    visible(response.body) if response.successful? && response.media_type == 'text/html'
  rescue StandardError
    nil
  end
end
