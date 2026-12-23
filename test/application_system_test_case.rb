require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [1400, 1400]

  # 창은 테스트끼리 함께 쓰므로, 앞에서 휴대폰 크기로 줄였어도 원래대로 시작한다.
  setup { current_window.resize_to(1400, 1400) }
end
