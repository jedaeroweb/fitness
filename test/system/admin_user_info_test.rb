require 'application_system_test_case'
require 'test_helpers/admin_setup'

class AdminUserInfoSystemTest < ApplicationSystemTestCase
  include AdminSetup

  test 'the bar under the member info opens the additional info and remembers it' do
    branch = create_branch('b1')
    user = create_admin(branch)
    kim, lee = %w[김하나 이두리].map.with_index do |name, i|
      User.create!(branch: branch, name: name, phone: "0100000300#{i}", user_additional_attributes: { company: "#{name}상사" })
    end
    plain = User.create!(branch: branch, name: '박세모', phone: '01000003009')
    4.times { |i| UserContent.create!(user: kim, content: "상담 내용 #{i} " + '무릎이 아파서 하체 운동은 가볍게 ' * (i + 1)) }
    visit new_user_session_path
    fill_in 'user[email]', with: user.email
    fill_in 'user[password]', with: PASSWORD
    find('[type=submit]').click
    assert_no_current_path new_user_session_path

    visit admin_user_path(kim)
    assert_no_text '김하나상사'
    shot 'info_closed'
    # 아이콘이 아닌 막대의 왼쪽 끝을 눌러도 열린다.
    bar = find('.card-more')
    bar.click(x: 10 - (bar.native.size.width / 2), y: 0)
    assert_text '김하나상사'
    # 노란색에서 서서히 원래 색으로 돌아온다.
    assert_equal 3, evaluate_script("[...document.querySelector('#user_additional_info').children].filter(e => e.getAnimations().length).length")
    shot 'info_fade'
    assert_selector '.card-more[aria-expanded=true]'
    assert_equal [true, true], evaluate_script(<<~JS), '추가정보는 등록일 앞에 나오고 막대는 본문과 같은 색이다'
      (() => { const top = id => document.getElementById(id).getBoundingClientRect().top, color = e => getComputedStyle(document.querySelector('#user_info_card ' + e)).backgroundColor
               return [top('field_trainer') <= top('field_company') && top('field_company') <= top('field_registration_date'), color('.card-more') === color('.card-body')] })()
    JS
    sleep 0.3
    shot 'info_open'

    # 아이콘들은 같은 크기로 제목과 한 줄에 놓인다.
    assert_equal [true] * 7, evaluate_script(<<~JS)
      [...document.querySelectorAll('.info-card .card-header')].map(header => {
        const middle = e => { const r = e.getBoundingClientRect(); return r.top + r.height / 2 }
        return [...header.querySelectorAll('h3, .card-tools a')].every(e => Math.abs(middle(e) - middle(header)) <= 1)
      })
    JS
    within('#user_memo_card') do
      assert_selector '.memo-rows li', count: 3
      assert_link '메모 4개 모두 보기'
      find('#add-user-memo').click
    end
    assert_selector '.modal.show textarea'
    visit admin_user_path(kim)
    find('.memo-rows a', text: '상담 내용 3').click
    assert_selector '.modal.show', text: '상담 내용 3'
    execute_script("localStorage.setItem('theme', 'light')")
    visit admin_user_path(kim)
    shot 'info_light'
    assert_equal true, evaluate_script("new Set(['.card-more', '.card-body'].map(e => getComputedStyle(document.querySelector('#user_info_card ' + e)).backgroundColor)).size === 1")
    current_window.resize_to(420, 1500)
    visit admin_user_path(kim)
    assert_selector '#user_wear_card'
    assert_equal true, evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')
    scroll_to find('#user_info_card')
    shot 'info_mobile'
    current_window.resize_to(1400, 1400)

    visit admin_user_path(plain)
    assert_text '등록된 메모가 없습니다.'
    # 추가정보가 없어도 채울 수 있게 나온다.
    assert_button '회사 입력'
    visit admin_user_path(lee)
    assert_text '이두리상사'
    find('.card-more').click
    assert_no_text '이두리상사'
    visit admin_user_path(kim)
    assert_selector '.card-more[aria-expanded=false]'
    assert_no_text '김하나상사'

    # 탭은 화면 너비가 달라도 모두 보이고 글자가 잘리지 않는다.
    [1920, 1400, 1200, 420].each do |width|
      current_window.resize_to(width, 1000)
      visit admin_home_locker_rentals_path(kim)
      assert_selector '.person-tabs a', count: 11
      assert_selector '.person-tabs a.active[aria-current=page]', count: 1, text: '락커대여'
      assert_equal [], evaluate_script("[...document.querySelectorAll('.person-tabs a')].filter(a => a.scrollWidth > a.clientWidth).map(a => a.textContent)"), width
      if width >= 1200
        tops = evaluate_script("['.person-tabs', '.profile-card'].map(e => Math.round(document.querySelector(e).getBoundingClientRect().top))")
        assert_equal tops.first, tops.last, '사진과 탭의 위쪽을 맞춘다'
      end
      scroll_to find('.person-tabs') if width == 420
      sleep 0.3
      shot "tabs_#{width}"
    end
    current_window.resize_to(1400, 1400)
    visit admin_user_path(kim)

    dismiss_confirm(/김하나 회원을 삭제할까요/) { find('#user_info_card .danger').click }
    assert_current_path admin_user_path(kim)
    accept_confirm { find('#user_info_card .danger').click }
    assert_text '김하나 회원이 삭제되었습니다.'
    assert_current_path admin_root_path
    assert_no_link '김하나'
    assert_not kim.reload.enable
    shot 'info_deleted'
  end

  private

  def shot(name)
    page.save_screenshot("#{ENV['SHOT_DIR']}/#{name}.png") if ENV['SHOT_DIR']
  end
end
