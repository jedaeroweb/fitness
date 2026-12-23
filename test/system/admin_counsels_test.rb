require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminCounselsSystemTest < ApplicationSystemTestCase
  include AdminSetup

  setup do
    @branch = create_branch('b1')
    user = create_admin(@branch)
    @fc = Admin.create!(branch: @branch, name: '담당FC', is_fc: true)
    @member = User.create!(branch: @branch, name: '김회원', phone: '01011112222')
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path
  end

  test 'register for a picked member, then use the list' do
    visit new_admin_counsel_path
    assert_button I18n.t('counsels.submit'), disabled: true
    within('#sale_user') do
      fill_in 'search_word', with: '김회'
      click_button I18n.t(:search)
      click_link '김회원'
      assert_selector '#user_name', text: '김회원'
    end
    assert_no_selector '#counsel_visitor'
    page.save_screenshot("#{ENV['SHOT_DIR']}/counsel_new.png") if ENV['SHOT_DIR']
    fill_in 'counsel[counsel_content_attributes][content]', with: '회원권 문의입니다. 3개월과 6개월 가격, 운동복 포함인지 알려 달라고 했습니다.'
    click_button I18n.t('counsels.submit')

    assert_selector '#counsel_list td', text: '김회원'
    assert_equal @member, Counsel.last.user

    # 담당자 바로 바꾸기
    assert_no_selector '.counsel_manager_form'
    find('.manager-td').click
    assert_no_selector '.manager-name'
    within('.manager-td') do
      select '담당FC'
      click_button I18n.t('counsels.change')
    end
    assert_selector '.manager-name', text: '담당FC'
    assert_no_selector '.counsel_manager_form'

    # 1400px 화면에서 가로 스크롤 없이 다 보여야 한다.
    assert evaluate_script("(e => e.scrollWidth <= e.clientWidth)(document.querySelector('.table-responsive'))")

    # 검색 폼은 접혀 있다가 탭을 누르면 열리고 상태가 유지된다.
    assert_no_field 's_counsel_type'
    click_link I18n.t('counsels.default_search')
    assert_field 's_counsel_type'
    choose I18n.t('counsels.periods.7')
    assert_equal (Date.current - 7).iso8601, find('#s_start_date').value
    check I18n.t('counsels.search_no_manager')
    assert_no_field 's_manager'
    page.save_screenshot(ENV['COUNSEL_SHOT']) if ENV['COUNSEL_SHOT']
    within('#search_counsel_default_form') { click_button I18n.t(:search) }
    assert_selector '#counsel_list td', text: I18n.t(:no_data)
    assert_field 's_counsel_type'
    click_link I18n.t('counsels.field_search')
    fill_in 's_search_word', with: '김회'
    within('#search_counsel_field_form') { click_button I18n.t(:search) }
    assert_selector '#counsel_list td', text: '김회원'

    page.save_screenshot("#{ENV['SHOT_DIR']}/counsel_list.png") if ENV['SHOT_DIR']
    find('.counsel-more').click
    assert_selector '#myModal .modal-body', text: '알려 달라고 했습니다.'
    sleep 0.5
    within('#myModal') { click_button I18n.t(:close) }
    assert_no_selector '#myModal.show'
    find('.counsel-content a:not(.counsel-more)').click
    assert_selector '#view-counsel .info-list', text: '010-1111-2222'
    page.save_screenshot("#{ENV['SHOT_DIR']}/counsel_show.png") if ENV['SHOT_DIR']
    current_window.resize_to(420, 900)
    assert evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')
    page.save_screenshot("#{ENV['SHOT_DIR']}/counsel_show_mobile.png") if ENV['SHOT_DIR']
    current_window.resize_to(1400, 1400)
    accept_confirm { find('#view-counsel .danger').click }
    assert_selector '#counsel_list td', text: I18n.t(:no_data)
  end

  test 'a visitor is entered in the panel under the member list' do
    visit new_admin_counsel_path(user_id: @member.id)
    assert_no_selector '#counsel_visitor'
    fill_in 'counsel[counsel_content_attributes][content]', with: '첫 방문'
    click_link I18n.t('locker_rentals.change_user')
    assert_button I18n.t('counsels.submit'), disabled: true
    assert_no_field 'counsel[user_name]'

    click_button I18n.t('counsels.visitor')
    fill_in 'counsel[user_name]', with: '박방문'
    # 회원을 검색해도 적던 내용은 남고, 회원을 고르면 비회원 칸은 닫힌다.
    within('#sale_user') do
      fill_in 'search_word', with: '없는사람'
      click_button I18n.t(:search)
      assert_text I18n.t(:no_data)
    end
    assert_field 'counsel[user_name]', with: '박방문'
    page.save_screenshot("#{ENV['SHOT_DIR']}/counsel_visitor.png") if ENV['SHOT_DIR']
    click_button I18n.t('counsels.submit')
    assert_current_path new_admin_counsel_path(user_id: @member.id) # 전화번호가 비어 있으면 보내지 않는다.
    fill_in 'counsel[user_phone]', with: '01033334444'
    click_button I18n.t('counsels.submit')
    assert_selector '#counsel_list td', text: '박방문'
    counsel = Counsel.last
    assert_equal [nil, '박방문', '첫 방문'], [counsel.user, counsel.temp_user.name, counsel.counsel_content.content]

    # 수정에서 회원으로 바꾼다.
    visit edit_admin_counsel_path(counsel)
    assert_field 'counsel[user_name]', with: '박방문'
    within('#sale_user') { click_link '김회원' }
    assert_no_selector '#counsel_visitor'
    page.save_screenshot("#{ENV['SHOT_DIR']}/counsel_edit.png") if ENV['SHOT_DIR']
    click_button I18n.t('counsels.submit')
    assert_selector '#counsel_list td', text: '김회원'
    assert_equal [@member, nil], [counsel.reload.user, counsel.temp_user]

    page.current_window.resize_to(420, 900)
    visit new_admin_counsel_path
    assert evaluate_script('document.documentElement.scrollWidth <= document.documentElement.clientWidth')
    page.save_screenshot("#{ENV['SHOT_DIR']}/counsel_mobile.png") if ENV['SHOT_DIR']
  end
end
