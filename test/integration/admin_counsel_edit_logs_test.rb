require 'test_helper'
require 'test_helpers/admin_setup'

class AdminCounselEditLogsTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    @admin_user = create_admin(@branch)
    @fc = Admin.create!(branch: @branch, name: '담당FC', is_fc: true)
    @member = User.create!(branch: @branch, name: '김회원', phone: '01011112222')
    log_in @admin_user
  end

  test 'editing a counsel shows up in the list and the detail' do
    counsel = create_counsel(user_name: '박방문', user_phone: '01033334444')
    patch admin_counsel_path(counsel), params: { counsel: {
      user_name: '새이름', user_phone: '01055556666', counsel_type: 'E', question_course: 'pt', manager_id: @fc.id, complete: '1',
      registered_date: '2026-02-01', change_content: '<b>정정</b>', counsel_content_attributes: { content: "<i>새</i>\n내용" }
    } }
    log = counsel.counsel_edit_logs.sole

    get admin_counsel_edit_logs_path
    assert_select '#counsel_edit_log_list tbody tr', 1
    assert_select '#counsel_edit_log_list td', text: '<b>정정</b>'
    assert_select '#counsel_edit_log_list td', text: '상담사'
    assert_select "a[href='#{admin_counsel_edit_log_path(log)}']", text: '8'
    get admin_counsel_edit_logs_path(list_type: 'module')
    assert_select '#counsel_edit_log_tiles .tile-card', { count: 1, text: /<b>정정<\/b>.*상담사.*삭제/m }
    get admin_counsel_edit_logs_path(list_type: 'list')
    assert_select '.translation_missing', 0

    get admin_counsel_edit_log_path(log)
    assert_select '.translation_missing', 0
    rows = css_select('#counsel_edit_log_fields tbody tr').to_h { |tr| c = tr.css('td').map { |td| td.text.squish }; [c[0], c[1..]] }
    assert_equal({ '상담회원' => %w[박방문 새이름], '전화번호' => %w[010-3333-4444 010-5555-6666], '구분' => %w[전화 방문],
                   '문의유형' => %w[회원권 PT], '담당자' => %w[입력안됨 담당FC], '상담결과' => %w[처리중 처리완료],
                   '내용' => ['원래 내용', '<i>새</i> 내용'] }, rows.except('상담일'))
    assert_equal 2, rows['상담일'].uniq.size
  end

  test 'searches by period, member and counsel' do
    old = create_log(create_counsel(user: @member), Time.zone.local(2026, 1, 10, 0, 0, 0))
    late = create_log(create_counsel(user_name: '박방문', user_phone: '010'), Time.zone.local(2026, 1, 10, 23, 59, 59))
    recent = create_log(old.counsel, Time.zone.local(2026, 2, 10, 12))

    { {} => [recent, late, old], { start_date: '2026-01-10', end_date: '2026-01-10' } => [late, old],
      { start_date: '2026-01-11' } => [recent], { end_date: '2026-01-09' } => [], { start_date: 'bad' } => [recent, late, old],
      { user_id: @member.id } => [recent, old], { counsel_id: old.counsel_id, start_date: '2026-02-01' } => [recent, old] }.each do |query, expected|
      get admin_counsel_edit_logs_path(query)
      assert_equal expected.map(&:id), listed_ids, query.inspect
    end
  end

  test 'logs of another branch are not reachable' do
    other = create_branch('b2')
    log = create_log(Counsel.create!(branch: other, user: User.create!(branch: other, name: 'x'), registered_date: '2026-01-01', counsel_content_attributes: { content: 'x' }))
    get admin_counsel_edit_logs_path
    assert_empty listed_ids
    get admin_counsel_edit_log_path(log)
    assert_response :not_found
    delete admin_counsel_edit_log_path(log)
    assert_response :not_found
    assert CounselEditLog.exists?(log.id)
  end

  test 'deleting a log keeps revisions increasing' do
    counsel = create_counsel(user: @member)
    first = create_log(counsel)
    counsel.update_with_log({ complete: true }, editor: nil)
    delete admin_counsel_edit_log_path(first)
    assert_redirected_to admin_counsel_edit_logs_path
    counsel.update_with_log({ complete: false }, editor: nil)
    assert_equal [2, 3], counsel.counsel_edit_logs.order(:id).pluck(:revision)
  end

  test 'log of a deleted counsel is listed without a link' do
    log = create_log(create_counsel(user: @member))
    log.counsel.update_columns(enable: false)
    get admin_counsel_edit_logs_path
    assert_equal [log.id], listed_ids
    assert_select "a[href='#{admin_counsel_path(log.counsel)}']", 0
  end

  test 'only administrators delete and readers cannot look' do
    log = create_log(create_counsel(user: @member))
    %w[sub_administrator operator sub_operator].each do |role|
      log_in create_admin(@branch, email: "#{role}@example.com", role: role)
      get admin_counsel_edit_logs_path
      assert_equal [log.id], listed_ids, role
      assert_select 'a[data-turbo-method=delete].btn-danger', 0
      delete admin_counsel_edit_log_path(log)
      assert_response :forbidden, role
    end
    log_in create_admin(@branch, email: 'rd@example.com', role: 'reader')
    get admin_counsel_edit_logs_path
    assert_response :forbidden
    log_in create_admin(@branch, email: 'ad@example.com', role: 'administrator')
    assert_difference('CounselEditLog.count', -1) { delete admin_counsel_edit_log_path(log) }
  end

  private

  def log_in(user)
    delete destroy_user_session_path
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end

  def create_counsel(**attributes)
    Counsel.create!(branch: @branch, registered_date: '2026-01-01', counsel_content_attributes: { content: '원래 내용' }, **attributes)
  end

  def create_log(counsel, time = Time.current)
    counsel.counsel_edit_logs.create!(revision: counsel.counsel_edit_logs.count + 1, created_at: time)
  end

  def listed_ids
    css_select("#counsel_edit_log_list a[href*='/counsel_edit_logs/']").map { |a| a['href'][/\d+\z/].to_i }.uniq
  end
end
