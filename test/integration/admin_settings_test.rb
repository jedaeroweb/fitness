require 'test_helper'
require 'test_helpers/admin_setup'

class AdminSettingsTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('본점')
    @me = create_admin(@branch)
    post user_session_path, params: { user: { email: @me.email, password: PASSWORD } }
  end

  test 'jobs and visit routes are registered, listed, shown, edited and deleted' do
    { Job => 'jobs', VisitRoute => 'visit_routes' }.each do |model, name|
      key = name.singularize
      get "/admin/#{name}"
      assert_select 'tbody td', /없습니다/
      post "/admin/#{name}", params: { key => { title: '', description: 'x' } }
      assert_response :unprocessable_entity
      assert_select '.alert-danger', 1
      assert_difference("#{model}.count", 1) { post "/admin/#{name}", params: { key => { title: '첫째', description: '설명글' } } }
      item = model.last
      follow_redirect!
      assert_select 'article h3', /첫째/
      assert_select '.info-list', /설명글/
      patch "/admin/#{name}/#{item.id}", params: { key => { title: '' } }
      assert_response :unprocessable_entity
      patch "/admin/#{name}/#{item.id}", params: { key => { title: '둘째' } }
      User.create!(branch: @branch, name: '김회원', user_additional_attributes: { "#{key}_id": item.id })
      get "/admin/#{name}"
      assert_equal ['둘째'], css_select('.setting-title').map(&:text)
      assert_match '회원이 1명', css_select('td .btn-danger').first['data-turbo-confirm']
      assert_select '.translation_missing', 0
      get css_select('.view-toggle a[title=타일형]').first['href']
      assert_select '.tile-card', { count: 1, text: /둘째.*설명글.*1명.*수정.*삭제/m }
      get "/admin/#{name}?list_type=list"
      delete "/admin/#{name}/#{item.id}"
      assert_response :see_other
      assert_not model.exists?(item.id)
    end
  end

  test 'branches show the people who are there now' do
    User.create!(branch: @branch, name: '김회원')
    User.create!(branch: @branch, name: '탈퇴', enable: false)
    get admin_branches_path
    assert_equal ['02-123-4567', '1명', '1명'], css_select('#branches tbody td').map { |td| td.text.strip }[1, 3]
    assert_select '#branches .badge', '내 지점'
    get admin_branch_path(@branch)
    assert_select '#show-branch .info-list', /cash/
    assert_select '#show-branch .btn-danger', 0
    get admin_branches_path(list_type: 'module')
    assert_select '.tile-card', { count: 1, text: /내 지점.*본점.*02-123-4567.*cash/m }
    assert_select '.tile-card .btn-danger', 0
  end
end
