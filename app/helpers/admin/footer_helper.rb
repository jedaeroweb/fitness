module Admin::FooterHelper
  # 언어 이름은 번역하지 않고 각 언어의 표기로 보여준다.
  SITE_LANGUAGES = { 'ko' => '한국어', 'en' => 'English', 'zh-CN' => '简体中文' }.freeze

  # Lucide 아이콘 (ISC)
  FOOTER_ICONS = {
    sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2v2"/><path d="M12 20v2"/><path d="m4.93 4.93 1.41 1.41"/><path d="m17.66 17.66 1.41 1.41"/><path d="M2 12h2"/><path d="M20 12h2"/><path d="m6.34 17.66-1.41 1.41"/><path d="m19.07 4.93-1.41 1.41"/>',
    moon: '<path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z"/>',
    languages: '<path d="m5 8 6 6"/><path d="m4 14 6-6 2-3"/><path d="M2 5h12"/><path d="M7 2h1"/><path d="m22 22-5-10-5 10"/><path d="M14 18h6"/>',
    check: '<path d="M20 6 9 17l-5-5"/>',
    chevron_up: '<path d="m18 15-6-6-6 6"/>'
  }.freeze

  def footer_icon(name, size: 18, css: nil)
    tag.svg(FOOTER_ICONS.fetch(name).html_safe, xmlns: 'http://www.w3.org/2000/svg', width: size, height: size,
            viewBox: '0 0 24 24', fill: 'none', stroke: 'currentColor', 'stroke-width': 2, 'stroke-linecap': 'round',
            'stroke-linejoin': 'round', class: css, 'aria-hidden': true)
  end

  def flag_icon(code)
    tag.span(class: "flag-icon flag-#{code}", 'aria-hidden': true)
  end

  # 사용자 화면 바닥글의 국기 그림
  LANGUAGE_FLAGS = { 'ko' => 'kr', 'en' => 'gb', 'zh-CN' => 'cn' }.freeze

  def language_flag(code)
    image_tag "/images/flags/#{LANGUAGE_FLAGS.fetch(code)}.svg", alt: '', class: 'flag'
  end

  # 보던 화면(검색 조건 포함)은 그대로 두고 언어만 바꾸는 주소.
  # 저장에 실패해서 다시 그린 화면은 같은 주소로 열 수 없으므로 돌아갈 곳을 따로 정한다.
  def switch_locale_path(code)
    return "#{controller_path.start_with?('users/registrations') ? (user_signed_in? ? edit_user_registration_path : new_user_registration_path) : request.path}?locale=#{code}" unless request.get? || request.head?

    "#{request.path}?#{request.query_parameters.merge('locale' => code).to_query}"
  end
end
