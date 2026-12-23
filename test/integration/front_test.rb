require 'test_helper'
require 'test_helpers/admin_setup'

# 회원이 보는 화면
class FrontTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    create_sales_masters
    @member = create_member('김회원', 'kim@example.com')
    @other = create_member('이회원', 'lee@example.com')
  end

  test 'guests see the landing page, header and footer' do
    get root_path
    assert_select '.site-header .logo[href="/"]', '제대로웹 헬스'
    assert_equal ['제대로웹 헬스', '기능', '요금', '사용 설명서', '자주 묻는 질문', '로그인', '회원가입'], css_select('.site-header nav a').map(&:text)
    assert_select '#features'
    assert_select '#pricing'
    assert_select '.hero .free-badge', '회원 1,000명까지 무료'
    assert_select '.features .panel', 6
    assert_select '.plans .panel', 3
    assert_select '.plans .plan-free a[href=?]', new_user_registration_path, '무료로 시작하기'
    %w[special premium].each { |plan| assert_select '.plans a[href=?]', new_user_registration_path(plan: plan), "#{plan.capitalize} 신청하고 시작하기" }
    assert_select '.site-footer [data-theme-toggle]'
    assert_equal %w[ko en zh-CN], css_select('.language-menu a').map { |a| a['hreflang'] }
    assert_equal '/users/login?locale=en', (get(new_user_session_path) && css_select('.language-menu a[hreflang=en]').first['href'])
    get trainers_path
    assert_select '.panel', /로그인하면/
    [messages_path, pts_path, exercises_path, edit_user_registration_path].each { |path| get(path) && assert_redirected_to(new_user_session_path) }
  end

  test 'icons exist and are linked from every layout' do
    [root_path, admin_root_path].each do |path|
      log_in_as create_admin(@branch) if path == admin_root_path
      get path
      hrefs = css_select('link[rel=icon], link[rel=apple-touch-icon]').map { |link| link['href'] }
      assert_equal %w[/favicon.ico /icon.svg /apple-touch-icon.png], hrefs
      hrefs.each { |href| assert_operator Rails.public_path.join(href.delete_prefix('/')).size, :>, 100 }
    end
  end

  test 'members only see their own records' do
    course = Course.create!(product: Product.create!(branch: @branch, title: '헬스 1달', price: 10_000))
    locker = create_locker(@branch)
    sale = { quantity: 1, start_date: Date.current, end_date: Date.current + 29, price: 10_000, payment_method: 'card', transaction_date: Date.current }
    assert Enroll.new(**sale, user_id: @member.id, course_id: course.id).save_sale(@branch.id)
    assert LockerRental.new(**sale, user_id: @member.id, locker_id: locker.id, no: 3).save_sale(@branch.id)
    type = MessageSendType.find_or_create_by!(id: 1) { |t| t.title = 'SMS' }
    messages = { '나에게' => 0, '전체공지' => 1 }.map { |title, all| Message.create!(branch: @branch, message_send_type: type, title: title, send_all: all, message_content_attributes: { content: "<b>#{title}</b>" }) }
    MessageReceiver.create!(message: messages.first, user: @member)
    Message.create!(branch: create_branch('b2'), message_send_type: type, title: '남의지점', send_all: 1, message_content_attributes: { content: 'x' })

    log_in_as @member
    get root_path
    assert_select 'h1', '안녕하세요, 김회원님'
    assert_select '.item-list strong', /헬스 1달/
    assert_select '.item-list strong', /여자락커 3번/
    get messages_path
    assert_equal %w[전체공지 나에게], css_select('.item-list strong').map(&:text)
    assert_select '.item-list b', 0 # 내용의 태그는 글자로만 보인다.
    get pts_path
    assert_select '.item-list li', 1

    log_in_as @other
    get root_path
    assert_select '.item-list', 0
    get messages_path
    assert_equal %w[전체공지], css_select('.item-list strong').map(&:text)
    get pts_path
    assert_select '.item-list li', 0
  end

  test 'trainers and exercises come from the same branch' do
    Admin.create!(branch: @branch, name: '박강사', is_trainer: true)
    Admin.create!(branch: @branch, name: '강사아님')
    other = create_branch('b2')
    Admin.create!(branch: other, name: '남의강사', is_trainer: true)
    [[@branch, '스쿼트'], [other, '남의운동']].each { |branch, title| Exercise.create!(branch: branch, title: title, exercise_category: ExerciseCategory.create!(branch: branch, title: '하체')) }
    log_in_as @member
    get trainers_path
    assert_equal %w[박강사], css_select('.trainer strong').map(&:text)
    get exercises_path
    assert_equal %w[스쿼트], css_select('.tiles strong').map(&:text)
  end

  test 'the ad is on top, but under the introduction on the landing page' do
    get root_path
    assert_select '#sl-ad', 1
    assert_select '#main > #sl-ad:last-child'
    log_in = -> { log_in_as @member }
    [new_user_session_path, new_user_registration_path, manual_path, faqs_path, log_in, root_path, trainers_path].each do |path|
      next path.call if path.respond_to?(:call)

      get path
      assert_response :success
      assert_select '#sl-ad', 1
      assert_select '#main > #sl-ad:first-child', 1, path
    end
  end

  test 'a failed sign up keeps a usable language link' do
    post user_registration_path, params: { user: { name: 'x', email: 'bad', password: '' } }
    assert_response :unprocessable_entity
    assert_select '#error_explanation li'
    assert_select '.language-menu a[hreflang=en][href=?]', "#{new_user_registration_path}?locale=en"
  end

  private

  def create_member(name, email) = User.create!(branch: @branch, name: name, email: email, phone: email, password: PASSWORD)

  # 비밀번호 로그인은 직원만 되므로, 회원은 저장된 로그인 쿠키로 들어간다.
  def log_in_as(user)
    jar = ActionDispatch::Request.new(Rails.application.env_config.deep_dup).cookie_jar
    jar.signed[:session_id] = user.sessions.create!.id
    cookies[:session_id] = jar[:session_id]
  end
end
