require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminUserFieldSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'the person in charge is set and removed in place' do
    branch = create_branch('b1')
    user = create_admin(branch)
    member = User.create!(branch: branch, name: '김회원')
    %w[박상담 이상담 최상담].each { |name| Admin.create!(branch: branch, name: name, is_fc: true) }
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path
    page.driver.browser.manage.window.resize_to(1400, 700)

    visit admin_user_path(member)
    look = -> { evaluate_script("(b => [getComputedStyle(b).borderTopColor === 'rgba(0, 0, 0, 0)', getComputedStyle(b.querySelector('i')).opacity])(document.querySelector('#field_fc_button'))") }
    find('h3', text: '사용자 정보').hover
    sleep 0.4
    assert_equal [true, '0'], look.call
    shot 'empty'
    find('#field_fc_button').hover
    sleep 0.4
    assert_equal [false, '1'], look.call
    shot 'hover'
    click_button '담당FC 선택'
    click_button '이상담'
    assert_selector '#field_fc .inline-button', text: '이상담'
    assert_selector '#field_fc .inline-saved', text: '저장됨'
    assert_equal 'field_fc_button', evaluate_script('document.activeElement.id')
    click_button '이상담'
    assert_selector '#field_fc .dropdown-item.active', text: '이상담'
    # 카드 밖으로 나가는 메뉴도 잘리지 않고 눌린다.
    assert_equal true, evaluate_script("(b => { const r = b.getBoundingClientRect(); return b.contains(document.elementFromPoint(r.left + 20, r.top + r.height / 2)) })(document.querySelector('#field_fc .dropdown-item.danger'))")
    shot 'menu'
    click_button '담당FC 해제'
    assert_button '담당FC 선택'
    assert_nil member.reload.user_fc
    click_button '담당강사 선택'
    assert_text '고를 수 있는 직원이 없습니다'
    assert_current_path admin_user_path(member)

    # 성별은 이름 옆에서 고치고, 이름을 고치는 동안에는 숨는다.
    click_button '성별 선택'
    assert_selector '#field_gender .dropdown-item svg', count: 2
    shot 'gender_menu'
    within('#field_gender') { click_button '여' }
    assert_selector '#field_gender .inline-button', text: '여'
    assert_selector '#field_gender .inline-saved', text: '저장됨'
    assert_equal false, member.reload.gender
    assert_equal true, evaluate_script(<<~JS), '이름과 성별은 한 줄에 붙어 있다'
      (() => { const [name, gender] = ['name', 'gender'].map(key => document.querySelector(`#field_${key}_button span`).getBoundingClientRect())
               const icon = document.querySelector('#field_gender_button svg').getBoundingClientRect()
               return icon.left > name.right && icon.left - name.right < 40 && icon.right < gender.left && Math.abs(gender.bottom - name.bottom) < 6 })()
    JS
    find('h3', text: '사용자 정보').hover
    sleep 3.2 if ENV['SHOT_DIR']
    shot 'gender'

    # 글자는 그 자리에서 입력 칸으로 바뀐다. 다른 칸에 적던 것은 저장해도 남는다.
    # 누른 항목만 입력 칸이 되고, 그때 값은 숨는다.
    open_fields = -> { evaluate_script("[...document.querySelectorAll('#user_info_card .inline-form')].filter(f => getComputedStyle(f).display !== 'none').map(f => f.querySelector('[name=value]').id)") }
    shown = ->(id) { evaluate_script("getComputedStyle(document.getElementById('#{id}')).display !== 'none'") }
    assert_equal [], open_fields.call
    click_button '전화번호 입력'
    assert_equal ['field_phone_input'], open_fields.call
    assert_equal false, shown.call('field_phone_button')
    fill_in 'field_phone_input', with: '01012'
    click_button '김회원'
    assert_equal 'field_name_input', evaluate_script('document.activeElement.id')
    assert_no_selector '#field_gender_button'
    shot 'edit'
    fill_in 'field_name_input', with: "박새이름\n"
    assert_selector '#field_name .inline-saved'
    assert_selector '#field_gender_button', text: '여'
    assert_selector '.profile-name', text: '박새이름'
    assert_selector '#user-list', text: '박새이름'
    assert_match '박새이름 회원', find('#delete_user')['data-turbo-confirm']
    assert_field 'field_phone_input', with: '01012'
    send_keys :tab
    find('#field_phone_input').send_keys(:escape)
    assert_no_field 'field_phone_input'
    assert_nil member.reload.phone

    User.create!(branch: branch, name: '남', phone: '01099998888')
    click_button '전화번호 입력'
    fill_in 'field_phone_input', with: "01099998888\n"
    assert_selector '#field_phone .inline-error'
    assert_field 'field_phone_input', with: '01099998888'
    shot 'error'
    find('#field_phone .btn-secondary').click
    assert_button '전화번호 입력'
    assert_no_selector '.inline-error'

    find('.card-more').click
    click_button '회사 입력'
    fill_in 'field_company_input', with: '제대로'
    find('#field_company .btn-primary').click
    assert_selector '#field_company .inline-button', text: '제대로'
    [1200, 420].each do |width|
      page.driver.browser.manage.window.resize_to(width, 900)
      find('#field_birthday_button').click if page.has_css?('#field_birthday_button', wait: 0)
      assert_equal true, evaluate_script("(c => c.scrollWidth <= c.clientWidth)(document.querySelector('#user_info_card .card-body'))"), width
      assert_equal ['field_birthday_input'], open_fields.call
      assert_equal 1, evaluate_script("document.querySelector('#field_name_button span').getClientRects().length && Math.round(document.querySelector('#field_name_button span').offsetHeight / parseFloat(getComputedStyle(document.querySelector('#field_name_button')).lineHeight))"), '이름이 꺾이지 않는다'
      execute_script("document.querySelector('#user_info_card').scrollIntoView()")
      sleep 0.3
      shot "width_#{width}"
    end
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/field_#{name}.png") if ENV['SHOT_DIR']
  end
end
