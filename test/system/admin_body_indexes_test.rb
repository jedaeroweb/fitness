require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminBodyIndexesSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'height and weights are entered and drawn' do
    branch = create_branch('b1')
    member = User.create!(branch: branch, name: '김회원', phone: '01011112222')
    [78.4, 77.9, 77.2, 77.5, 76.1, 75.3, 74.8].each_with_index { |weight, i| member.user_weights.create!(weight: weight, created_at: (70 - i * 9).days.ago) }
    user = create_admin(branch)
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_home_body_indexes_path(member)
    within('#user_height') do
      fill_in 'user_height_height', with: '175.5'
      click_button '저장'
    end
    assert_selector '#user_height strong', text: '175.5'
    within('#user_height') do
      click_button '수정'
      fill_in 'user_height_height', with: '176'
      click_button '취소'
      click_button '수정'
      assert_field 'user_height_height', with: '175.5'
      fill_in 'user_height_height', with: '176'
      click_button '저장'
    end
    assert_selector '#user_height strong', text: '176cm'

    fill_in 'user_weight_weight', with: '74.2'
    click_button '추가'
    assert_selector '#weight_list tbody tr', count: 8
    assert_selector '#weight_chart circle.dot', minimum: 8
    shot 'body_light'
    find('#weight_chart').send_keys(:left, :left)
    assert_selector '.weight-chart-tip', text: '74.8kg'
    shot 'body_tip'
    find('#weight_chart').hover
    assert_selector '.weight-chart-tip', text: 'kg'

    accept_confirm { first('#weight_list .btn-danger').click }
    assert_selector '#weight_list tbody tr', count: 7
    find('[data-theme-toggle]').click
    current_window.resize_to(420, 1400)
    visit admin_home_body_indexes_path(member)
    assert_selector '#weight_chart svg'
    assert evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')
    execute_script("document.querySelector('#new_user_weight').scrollIntoView({ behavior: 'instant' })")
    sleep 0.3
    shot 'body_mobile'
    accept_confirm { find('#user_height .btn-danger').click }
    assert_no_selector '#user_height strong'
    assert_field 'user_height_height'
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
