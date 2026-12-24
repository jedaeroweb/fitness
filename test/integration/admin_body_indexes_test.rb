require 'test_helper'
require 'test_helpers/admin_setup'

class AdminBodyIndexesTest < ActionDispatch::IntegrationTest
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    @member = User.create!(branch: @branch, name: '김회원')
    log_in create_admin(@branch)
  end

  test 'the height is added once, changed and removed' do
    get body_path
    assert_select '#user_height form[hidden]', 0
    add_height 175.5
    assert_redirected_to body_path
    follow_redirect!
    assert_select '#user_height strong', '175.5cm'
    assert_select '#user_height form[hidden]', 1
    add_height 180
    assert flash[:alert].present?
    height = UserHeight.sole
    patch admin_user_height_path(height), params: { user_height: { height: 176, user_id: 999 } }
    assert_equal [176.0, @member.id], height.reload.values_at(:height, :user_id)
    patch admin_user_height_path(height), params: { user_height: { height: 5 } }
    assert_match(/키/, flash[:alert])
    assert_equal 176.0, height.reload.height
    delete admin_user_height_path(height)
    assert_equal 0, UserHeight.count
  end

  test 'weights pile up with their date and can only be removed' do
    get body_path
    assert_select '#weight_list, #weight_chart', 0
    assert_select "#new_user_weight input[type=date][value='#{Date.current}'][max='#{Date.current}']"
    add_weight 70, Date.current - 10
    follow_redirect!
    assert_select '#weight_list tbody tr', 1
    assert_select '#weight_chart_empty', 1
    add_weight 72, Date.current - 10
    add_weight 69.5, Date.current
    get body_path
    assert_equal %w[69.5kg 72kg 70kg], css_select('#weight_list tbody td:nth-child(2)').map(&:text)
    points = JSON.parse(css_select('#weight_chart').first['data-weight-chart-points-value'])
    assert_equal [[(Date.current - 10).iso8601, 71.0], [Date.current.iso8601, 69.5]], points
    assert_select '.translation_missing', 0

    assert_no_difference('UserWeight.count') do
      [[70, Date.current + 1], [70, ''], [70, 'x'], [5, Date.current], ['', Date.current]].each do |weight, date|
        add_weight weight, date
        assert flash[:alert].present?, [weight, date].inspect
      end
    end
    assert_difference('UserWeight.count', -1) { delete admin_user_weight_path(UserWeight.last) }
    assert_redirected_to body_path
    patch "/admin/user_weights/#{UserWeight.last.id}", params: { user_weight: { weight: 1 } }
    assert_response :not_found
  end

  test 'the list is paged but the chart has every date' do
    12.times { |i| UserWeight.create!(user: @member, weight: 70 + i, created_at: i.days.ago) }
    get admin_home_body_indexes_path(@member, weight_page: 2)
    assert_select '#weight_list tbody tr', 2
    assert_equal 12, JSON.parse(css_select('#weight_chart').first['data-weight-chart-points-value']).size
  end

  test 'other branches and readers are refused' do
    foreign = User.create!(branch: create_branch('b2'), name: 'x')
    height = foreign.create_user_height!(height: 170)
    weight = foreign.user_weights.create!(weight: 70)
    [-> { add_height 170, foreign }, -> { add_weight 70, Date.current, foreign }, -> { patch admin_user_height_path(height), params: { user_height: { height: 1 } } },
     -> { delete admin_user_height_path(height) }, -> { delete admin_user_weight_path(weight) }].each do |request|
      request.call
      assert_response :not_found
    end

    @member.create_user_height!(height: 170)
    mine = @member.user_weights.create!(weight: 70)
    log_in create_admin(@branch, email: 'rd@example.com', role: 'reader')
    get body_path # 조회만 할 수 있다.
    assert_response :success
    assert_select '#main form[method=post], main form[method=post]', 0
    delete admin_user_weight_path(mine)
    assert_response :forbidden
    add_weight 70, Date.current
    assert_response :forbidden
  end

  test 'a signed in person saves their own weight on the front' do
    get new_user_weight_path
    assert_response :success
    assert_difference('UserWeight.count', 1) { post user_weights_path, params: { user_weight: { weight: 71, user_id: @member.id } } }
    assert_redirected_to root_path
    assert_not_equal @member.id, UserWeight.last.user_id
    post user_weights_path, params: { user_weight: { weight: 1 } }
    assert_response :unprocessable_entity
  end

  private

  def body_path = admin_home_body_indexes_path(@member)

  def add_height(height, user = @member) = post(admin_user_heights_path, params: { user_height: { user_id: user.id, height: height } })

  def add_weight(weight, date, user = @member) = post(admin_user_weights_path, params: { user_weight: { user_id: user.id, weight: weight, measured_on: date } })

  def log_in(user)
    delete destroy_user_session_path
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
  end
end
