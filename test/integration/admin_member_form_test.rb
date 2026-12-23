require 'test_helper'
require 'test_helpers/admin_setup'

class AdminMemberFormTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    user = create_admin(@branch)
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
    @routes = %w[지인추천 간판].map { |title| VisitRoute.create!(title: title) }
    @job = Job.create!(title: '교육')
    @member = User.create!(branch: @branch, name: '김회원')
  end

  test 'additional info is saved, changed, kept and cleared' do
    save visit_route_id: @routes[0].id, job_id: @job.id, company: '제대로웹'
    assert_equal [@routes[0].id, @job.id, '제대로웹'], additional
    get admin_user_path(@member)
    %w[지인추천 교육 제대로웹].each { |text| assert_select '#user_additional_info .inline-button span', text }
    get edit_admin_user_path(@member)
    assert_select "select[name='user[user_additional_attributes][visit_route_id]'] option[selected]", '지인추천'
    assert_select "input[name='user[user_additional_attributes][company]'][value='제대로웹']"
    assert_equal [@routes[0].id, @job.id, '제대로웹'], additional, '수정 화면을 열기만 해도 지워지면 안 된다'

    save visit_route_id: @routes[1].id, job_id: '', company: '제대로웹'
    assert_equal [@routes[1].id, nil, '제대로웹'], additional
    assert_equal [0, 1, 0], [*@routes, @job].map { |record| record.reload.user_additionals_count }
    assert_equal 1, UserAdditional.count

    save visit_route_id: '', job_id: '', company: ' '
    assert_equal 0, UserAdditional.count
    assert_equal 0, @routes[1].reload.user_additionals_count
  end

  test 'a new member gets additional info only when something is filled in' do
    post admin_users_path, params: { user: { name: '새회원', user_additional_attributes: { visit_route_id: '', job_id: @job.id, company: '' } } }
    assert_equal @job, User.find_by!(name: '새회원').user_additional.job
    post admin_users_path, params: { user: { name: '빈회원', user_additional_attributes: { visit_route_id: '', job_id: '', company: '' } } }
    assert_nil User.find_by!(name: '빈회원').user_additional
  end

  test 'a mistake shows the form again with what was typed and saves nothing' do
    blank = { user_fc_attributes: { admin_id: '' }, user_trainer_attributes: { admin_id: '' } }
    typed = { visit_route_id: @routes[1].id, job_id: '', company: '가' * 61 }
    patch admin_user_path(@member), params: { user: { name: '바꾼이름', user_additional_attributes: typed, **blank } }
    assert_form_kept
    assert_equal '김회원', @member.reload.name
    post admin_users_path, params: { user: { name: '새회원', user_additional_attributes: typed, **blank } }
    assert_form_kept
    post admin_users_path, params: { user: { name: '', user_additional_attributes: { visit_route_id: '', job_id: '', company: '' }, **blank } }
    assert_response :unprocessable_entity
    assert_nil User.find_by(name: '새회원')
    assert_equal 0, UserAdditional.count
  end

  private

  def save(additional)
    patch admin_user_path(@member), params: { user: { name: @member.name, user_additional_attributes: additional } }
    assert_redirected_to admin_user_path(@member)
  end

  def additional
    UserAdditional.find_by!(user_id: @member.id).values_at(:visit_route_id, :job_id, :company)
  end

  def assert_form_kept
    assert_response :unprocessable_entity
    assert_select '#error_explanation, .alert-danger, .error_explanation'
    assert_select "input[name='user[user_additional_attributes][company]'][value='#{'가' * 61}']"
    assert_select "select[name='user[user_additional_attributes][visit_route_id]'] option[selected]", '간판'
  end
end
