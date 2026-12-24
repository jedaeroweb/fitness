require 'test_helper'
require 'test_helpers/admin_setup'

class AdminMenuTest < ActionDispatch::IntegrationTest
  include AdminSetup

  # 화면이 이미 있는 메뉴
  READY = %w[notices roles permissions branches jobs visit_routes counsel_edit_logs].freeze

  setup { @branch = create_branch('b1') }

  test 'super administrator sees every item and existing screens open' do
    log_in create_admin(@branch)
    get admin_counsels_path
    assert_select '#main-menu .sub-menu a', 16
    assert_select '#main-menu details[open]', 0
    assert_select '#main-menu .translation_missing', 0

    broken = READY.reject do |name|
      get "/admin/#{name}"
      response.successful? && css_select('#main-menu details[open] li.active').one?
    rescue StandardError => e
      puts "#{name}: #{e.class} #{e.message.lines.first}"
    end
    assert_empty broken
  end

  test 'one main menu and one section tab are marked for each screen' do
    log_in create_admin(@branch)
    { admin_root_path => %w[회원 회원], admin_check_ins_path => %w[회원 입출입], admin_searches_path => %w[회원 검색], admin_enrolls_path => [nil, nil],
      admin_locker_rentals_path => [nil, nil], admin_courses_path => [nil, nil], admin_products_path => %w[상품 상품], admin_messages_path => [nil, nil],
      admin_counsels_path => [nil, false], admin_employees_path => [nil, false], admin_jobs_path => [nil, false] }.each do |path, (menu, tab)|
      get path
      assert_response :success, path
      assert_select '#main-menu li.active', { count: 1, text: menu && /#{menu}/ }.compact, path
      assert_select '#admin-header .section-tab.active', { count: tab == false ? 0 : 1, text: tab || nil }.compact, path
      assert_select '#admin-header .header-title', tab == false ? 1 : 0, path
      assert_select '#admin-header .translation_missing, #main-menu .translation_missing, #admin-footer .translation_missing', 0
      assert_select '#p_logout[data-method=delete]', 1
      assert_select '#admin-footer [data-theme-toggle]', 1
    end
  end

  test 'the footer switches the language and keeps the screen and its conditions' do
    log_in create_admin(@branch)
    get admin_employees_path(search_word: '김')
    assert_select '.footer-lang-menu a', 3
    assert_select '.footer-lang-menu a.active', { count: 1, text: '한국어' }
    link = css_select('.footer-lang-menu a[lang=en]').first['href']
    assert_equal admin_employees_path(search_word: '김', locale: 'en'), link

    %w[en zh-CN].each do |locale|
      get admin_root_path(locale: locale)
      # 언어를 바꿔도 모든 메뉴가 열리고, 다음 화면에서도 유지된다.
      links = css_select('#main-menu .menu-list > li > a').map { |a| a['href'] } + READY.map { |name| "/admin/#{name}" } +
              [admin_products_path, new_admin_product_path, admin_check_ins_path, admin_searches_path, admin_lockers_path, admin_sports_wears_path, admin_sports_wear_rentals_path,
               admin_prepared_messages_path, new_admin_enroll_path, new_admin_user_path, new_admin_employee_path]
      broken = links.reject do |path|
        get path
        response.successful? && css_select("html[lang='#{locale}']").one? && css_select('#admin-footer .translation_missing').empty?
      rescue StandardError => e
        puts "#{path}: #{e.class} #{e.message.lines.first}"
      end
      assert_equal [], broken, locale
      assert_includes ActionController::Base.helpers.number_to_currency(1000, locale: locale), '₩1,000'
    end
  end

  test 'only the two highest roles see and use the settings' do
    records = { 'branches' => @branch, 'jobs' => Job.create!(title: '회사원'), 'visit_routes' => VisitRoute.create!(title: '지인추천') }
    Role::RANKS.each_with_index do |role, rank|
      log_in create_admin(@branch, email: "#{role}@example.com", role: role)
      get admin_counsels_path
      assert_select '#main-menu > nav > ul > li:last-child', rank < 2 ? /설정/ : /관리자메뉴/
      assert_equal [('company' if rank.zero?), *(records.keys if rank < 2)].compact, css_select('#setting-menu .sub-menu a').map { |a| a['href'].delete_prefix('/admin/') }, role
      assert_empty css_select('#admin-menu .sub-menu a').map { |a| a['href'].delete_prefix('/admin/') } & records.keys

      records.each do |name, record|
        ["/admin/#{name}", "/admin/#{name}/new", "/admin/#{name}/#{record.id}", "/admin/#{name}/#{record.id}/edit"].each do |path|
          get path
          assert_response rank < 2 ? :success : :forbidden, "#{role} #{path}"
        end
        key = name.singularize
        patch "/admin/#{name}/#{record.id}", params: { key => { title: "#{role} 수정" } }
        assert_equal rank < 2, record.reload.title == "#{role} 수정", "#{role} #{name}"
        next if rank < 2

        assert_no_difference("#{key.camelize}.count") do
          post "/admin/#{name}", params: { key => { title: 'x' } }
          assert_response :forbidden
          delete "/admin/#{name}/#{record.id}"
          assert_response :forbidden
        end
      end
      # 회원 등록에서 직업과 방문경로를 고르는 것은 그대로 된다.
      next if role == 'reader'

      get new_admin_user_path
      assert_response :success
      [Job, VisitRoute].each { |model| assert_select 'option', { text: model.first.title }, role }
      delete destroy_user_session_path
    end
  end

  test 'the top of the menu shows the company and its picture only when there is one' do
    log_in create_admin(@branch)
    @branch.company.update!(title: '튼튼헬스')
    get admin_root_path
    assert_select '.menu-brand .menu-company', '튼튼헬스'
    assert_select '.menu-brand .menu-logo', 0
    file = Rack::Test::UploadedFile.new(Rails.root.join('public/icon.png'), 'image/png')
    picture = CompanyPicture.create!(company: @branch.company, picture: file)
    get admin_root_path
    assert_select ".menu-brand img.menu-logo[src='#{picture.picture.small_thumb.url}']", 1
    picture.update!(enable: false)
    get admin_root_path
    assert_select '.menu-brand .menu-logo', 0
  end

  test 'reader sees only what the role allows' do
    log_in create_admin(@branch, role: 'reader')
    get admin_counsels_path
    links = css_select('#main-menu .sub-menu a').map { |a| a['href'].delete_prefix('/admin/') }
    assert_equal %w[notices error_reports counsel_requests user_stop_requests], links
  end

  private

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end
end
