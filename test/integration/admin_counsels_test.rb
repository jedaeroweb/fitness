require 'test_helper'
require 'test_helpers/admin_setup'
require 'zip'

class AdminCounselsTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    @admin_user = create_admin(@branch)
    @fc = Admin.create!(branch: @branch, name: '담당FC', is_fc: true)
    @member = User.create!(branch: @branch, name: '김회원', phone: '010-1111-2222')
    log_in @admin_user
  end

  test 'creates a counsel for a visitor and for a member' do
    assert_difference('TempUser.count', 1) { post_counsel(user_name: '박방문', user_phone: '010-3333-4444') }
    assert_redirected_to admin_counsels_path
    visitor = Counsel.last
    assert_equal ['박방문', '01033334444'], [visitor.temp_user.name, visitor.temp_user.phone]
    assert_equal '가' * 25 + '…', visitor.title

    assert_no_difference('TempUser.count') { post_counsel(user_id: @member.id, user_name: 'x', user_phone: '') }
    assert_equal @member, Counsel.last.person

    get admin_counsels_path
    assert_select '#counsel_list tbody tr', 2
    assert_select 'td.phone', text: '010-3333-4444'
    assert_select "a[href='#{admin_temp_user_path(visitor.temp_user)}']", text: '박방문'
    get admin_temp_user_path(visitor.temp_user)
    assert_response :success
    get admin_counsel_path(visitor, popup: true)
    assert_select '.modal-body', text: /가가/
  end

  test 'invalid counsels are not saved' do
    assert_no_difference(['Counsel.count', 'TempUser.count']) do
      post_counsel(user_name: '', user_phone: '')
      assert_response :unprocessable_entity
      post_counsel(user_name: 'a', user_phone: '010', counsel_type: 'D')
      assert_response :unprocessable_entity
      other = User.create!(branch: create_branch('b2'), name: 'other')
      post_counsel(user_id: other.id)
      assert_response :unprocessable_entity
    end
  end

  test 'the form has the same member picker as enrollment' do
    foreign = User.create!(branch: create_branch('b3'), name: '남의회원')
    [new_admin_counsel_path, new_admin_enroll_path].each do |path|
      get path
      assert_select 'aside turbo-frame#sale_user #user_select_list a', /김회원/
    end
    get new_admin_counsel_path(user_id: foreign.id)
    assert_select '#counsel_user_id[value]', 0
    get new_admin_counsel_path(user_id: @member.id)
    assert_select '#user_name', '김회원'
    assert_select "#counsel_user_id[value='#{@member.id}']"
    assert_select '#counsel_visitor[hidden]'

    # 저장에 실패하면 적던 내용이 그대로 나온다.
    post_counsel(user_name: '박방문', user_phone: '')
    assert_select '#counsel_visitor_fields:not([disabled]) input[value=박방문]'
    post_counsel(user_id: foreign.id)
    assert_select '#user_info', 0
    assert_not_includes response.body, '남의회원'

    # 목록 쪽수(page)는 회원 목록에 영향을 주지 않고, 회원을 뺀 채로는 저장되지 않는다.
    counsel = create_counsel('박방문', '01033334444')
    get edit_admin_counsel_path(counsel, page: 3)
    assert_select '#user_select_list a', /김회원/
    assert_select "a[href='#{admin_counsels_path(page: 3)}']"
    counsel.update!(user_id: @member.id)
    patch admin_counsel_path(counsel), params: { counsel: { user_id: '' } }
    assert_response :unprocessable_entity
    assert_equal @member, counsel.reload.user
  end

  test 'searches by default conditions and by field' do
    a = create_counsel('박방문', '01033334444', manager: @fc, complete: true, question_course: 'pt', registered_date: '2026-01-10')
    b = create_counsel('이방문', '01055556666', counsel_type: 'E', registered_date: '2026-02-10')
    c = Counsel.create!(branch: @branch, user: @member, registered_date: '2026-03-10', counsel_content_attributes: { content: 'c' })

    { { complete: '1' } => [a], { complete: '0' } => [b, c], { manager: @fc.id } => [a], { no_manager: '1' } => [b, c],
      { counsel_type: 'E' } => [b], { question_course: 'pt' } => [a], { start_date: '2026-02-10' } => [b, c],
      { start_date: '2026-01-01', end_date: '2026-02-09' } => [a], { start_date: 'bad' } => [a, b, c],
      { search_type: 'field', search_field: 'name', search_word: '방문' } => [a, b],
      { search_type: 'field', search_field: 'name', search_word: '김' } => [c],
      { search_type: 'field', search_field: 'phone', search_word: '010-1111' } => [c],
      { search_type: 'field', search_field: 'name', search_word: '%' } => [] }.each do |query, expected|
      get admin_counsels_path(query)
      assert_response :success
      assert_equal expected.map(&:id).sort, css_select('#counsel_list td form').map { |f| f['action'][%r{counsels/(\d+)/}, 1].to_i }.sort, query.inspect
    end
  end

  test 'update records a log and moves between visitor and member' do
    counsel = create_counsel('박방문', '01033334444')
    patch admin_counsel_path(counsel), params: { counsel: { user_id: @member.id, user_name: @member.name, user_phone: @member.phone, complete: '1', change_content: '회원 등록' } }
    assert_redirected_to admin_counsels_path
    counsel.reload
    assert_equal [@member, nil, true], [counsel.person, counsel.temp_user, counsel.complete]
    log = counsel.counsel_edit_logs.first
    assert_equal ['회원 등록', 1, @admin_user.admin], [log.content, log.revision, log.admin]
    assert_equal %w[complete user_name user_phone], log.counsel_edit_log_fields.pluck(:field).sort

    patch admin_counsel_path(counsel), params: { counsel: { user_id: '', user_name: '새이름', user_phone: '0212345678' } }
    assert_equal '새이름', counsel.reload.temp_user.name
    assert_nil counsel.user_id
  end

  test 'change reason is required except for the super administrator' do
    counsel = create_counsel('박방문', '01033334444')
    log_in create_admin(@branch, email: 'op@example.com', role: 'operator')
    patch admin_counsel_path(counsel), params: { counsel: { complete: '1' } }
    assert_response :unprocessable_entity
    assert_not counsel.reload.complete
    patch admin_counsel_path(counsel), params: { counsel: { complete: '1', change_content: '완료' } }
    assert counsel.reload.complete
  end

  test 'reader can look but not change' do
    counsel = create_counsel('박방문', '01033334444')
    log_in create_admin(@branch, email: 'rd@example.com', role: 'reader')
    get admin_counsels_path
    assert_response :success
    assert_select '.counsel_manager_form', 0
    patch change_manager_admin_counsel_path(counsel), params: { manager_id: @fc.id }
    assert_response :forbidden
    post assign_manager_admin_counsels_path, params: { manager_id: @fc.id }
    assert_response :forbidden
    assert_nil counsel.reload.manager_id
  end

  test 'changes one manager and assigns the rest at once' do
    a = create_counsel('a', '01033334444')
    b = create_counsel('b', '01033335555', complete: true)
    c = create_counsel('c', '01033336666')
    other = Admin.create!(branch: @branch, name: 'fc2', is_fc: true)

    patch change_manager_admin_counsel_path(a, complete: '0'), params: { manager_id: @fc.id }
    assert_redirected_to admin_counsels_path(complete: '0')
    assert_equal @fc, a.reload.manager

    post assign_manager_admin_counsels_path(no_manager: 1, complete: '0'), params: { manager_id: other.id }
    assert_equal [@fc, nil, other], [a, b, c].map { |counsel| counsel.reload.manager }
    patch change_manager_admin_counsel_path(a), params: { manager_id: '' }
    assert_nil a.reload.manager
  end

  test 'delete hides the counsel and other branches are not reachable' do
    counsel = create_counsel('박방문', '01033334444')
    delete admin_counsel_path(counsel)
    assert_redirected_to admin_counsels_path
    assert_equal false, counsel.reload.enable
    get admin_counsels_path
    assert_select '#counsel_list td form', 0

    foreign = Counsel.create!(branch: create_branch('b2'), registered_date: Date.current, user_name: 'x', user_phone: '0101234567', counsel_content_attributes: { content: 'x' })
    get admin_counsel_path(foreign)
    assert_response :not_found
  end

  test 'counsels without a person are still listed, exported and assignable' do
    counsel = create_counsel('박방문', '01033334444')
    counsel.temp_user.delete
    get admin_counsels_path
    assert_select '#counsel_list td', text: I18n.t('counsels.deleted_user')
    get edit_admin_counsel_path(counsel)
    assert_response :success
    get admin_counsels_path(format: :xlsx)
    assert_response :success
    patch change_manager_admin_counsel_path(counsel), params: { manager_id: @fc.id }
    assert_equal @fc, counsel.reload.manager
  end

  test 'exports searched counsels to excel' do
    create_counsel('박방문', '01033334444', complete: true, content: '=1+1')
    create_counsel('제외', '01033335555')
    get admin_counsels_path(format: :xlsx, complete: '1')
    assert_response :success
    sheet = Zip::File.open_buffer(StringIO.new(response.body)).read('xl/worksheets/sheet1.xml').force_encoding('UTF-8')
    assert_includes sheet, '박방문'
    assert_includes sheet, '010-3333-4444'
    assert_not_includes sheet, '제외'
    assert_not_includes sheet, '<f>'
  end

  test 'message goes to the searched people including visitors' do
    MessageSendType.find_or_create_by!(id: 1) { |t| t.title = 'SMS' }
    create_counsel('박방문', '01033334444', complete: true)
    create_counsel('제외', '01033335555')
    2.times { Counsel.create!(branch: @branch, user: @member, complete: true, registered_date: Date.current, counsel_content_attributes: { content: 'c' }) }

    get new_admin_message_path(counsel_search: 1, complete: '1')
    assert_response :success
    assert_select 'p', text: I18n.t('counsels.searched_people', count: 2)
    action = css_select('form[data-controller="message-form"]').first['action']

    sent = []
    fake = Object.new
    fake.define_singleton_method(:send_message) { |**args| sent << args; { 'result_code' => 1, 'message' => 'ok', 'success_cnt' => 2, 'msg_type' => 'SMS' } }
    original = AligoClient.method(:new)
    keys = { 'ALIGO_USER_ID' => 'i', 'ALIGO_API_KEY' => 'k' }
    before = ENV.to_h.slice(*keys.keys)
    begin
      AligoClient.define_singleton_method(:new) { fake }
      ENV.update(keys)
      post action, params: { message: { title: 't', message_content_attributes: { content: 'body' } } }
    ensure
      AligoClient.define_singleton_method(:new, original)
      keys.each_key { |key| ENV[key] = before[key] }
    end
    assert_redirected_to admin_message_path(Message.last)
    assert_equal %w[01011112222 01033334444], sent.first[:receivers].map(&:first).sort
    assert_equal [1, 1], [Message.last.message_receivers.count, Message.last.message_temp_receivers.count]
    get admin_messages_path
    assert_select 'td', text: '김회원, 박방문'
  end

  test 'the list shows the content once and offers more only when it is cut' do
    exact = create_counsel('짧은', '01000000001', content: '가' * 26)
    long = create_counsel('긴', '01000000002', content: "<b>#{'나' * 20}</b>\n둘째 줄")
    get admin_counsels_path
    assert_equal 1, css_select('#counsel_list th').count { |th| th.text.start_with?('내용') }
    assert_equal css_select('#counsel_list th').size, css_select('#counsel_list tbody tr').first.css('> td').size
    texts = css_select('.counsel-content a:not(.counsel-more)').to_h { |link| [link['href'], link.text] }
    assert_equal '가' * 26, texts[admin_counsel_path(exact)]
    assert_equal "<b>#{'나' * 20}</…", texts[admin_counsel_path(long)]
    assert_equal [admin_counsel_path(long)], css_select(".counsel-more[data-action='click->modal#open']").pluck('href')
    get admin_counsel_path(long, popup: true)
    assert_select '.modal-body', /둘째 줄/
  end

  test 'the detail page shows everything the list does' do
    counsel = create_counsel('방문자', '01000000001', content: "<b>첫 줄</b>\n둘째 줄", manager: @fc, admin: @fc, counsel_type: 'E', question_course: 'pt', registered_date: '2026-03-10', complete: true)
    empty = Counsel.create!(branch: @branch, user: @member, registered_date: Date.current, counsel_content_attributes: { content: '문의' })
    [counsel, empty].each do |item|
      get admin_counsels_path
      row = css_select('#counsel_list tbody tr').find { |tr| tr.at("a[href='#{admin_counsel_path(item)}']") }
      name, phone, type, course, date, result = [3, 4, 5, 6, 8, 9].map { |n| row.at("> td:nth-child(#{n})").text.strip }
      get admin_counsel_path(item)
      shown = css_select('#view-counsel .info-list > div').to_h { |div| [div.at('dt').text, div.at('dd').text.strip] }
      assert_equal({ '상담회원' => name, '전화번호' => phone, '구분' => type, '문의유형' => course, '상담일' => date, '상담결과' => result },
                   shown.slice('상담회원', '전화번호', '구분', '문의유형', '상담일', '상담결과'))
      assert_equal item == counsel ? [@fc.name] * 2 : ['입력안됨'] * 2, shown.values_at('담당자', '상담자')
      assert_select '#view-counsel .translation_missing', 0
    end
    get admin_counsel_path(counsel)
    assert_select '.info-card h2 .badge', '비회원 상담'
    assert_select '.counsel-text', /<b>첫 줄<\/b>\s+둘째 줄/
    assert_select '.card-tools a', 2
    log_in create_admin(@branch, email: 'rd2@example.com', role: 'reader')
    get admin_counsel_path(counsel)
    assert_select '.card-tools a', 0
  end

  private

  def log_in(user)
    delete destroy_user_session_path
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end

  def post_counsel(**attributes)
    post admin_counsels_path, params: { counsel: { counsel_type: 'A', question_course: 'default', complete: '0', registered_date: '2026-12-22',
                                                   counsel_content_attributes: { content: '가' * 40 } }.merge(attributes) }
  end

  def create_counsel(name, phone, content: '내용', **attributes)
    Counsel.create!({ branch: @branch, user_name: name, user_phone: phone, registered_date: Date.current, counsel_content_attributes: { content: content } }.merge(attributes))
  end
end
