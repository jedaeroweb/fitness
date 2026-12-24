# 사용자 화면의 검색엔진용 정보. 검색에 나올 화면은 INDEXED 뿐이고 나머지는 모두 noindex 다.
module SeoHelper
  # 요청의 Host 를 쓰면 다른 주소로 들어왔을 때 대표 주소가 달라지므로 고정한다. robots.txt 와 같아야 한다.
  SITE_URL = 'https://fitness.jedaeroweb.co.kr'.freeze
  INDEXED = { 'home' => %w[index], 'users/registrations' => %w[new], 'faqs' => %w[index], 'manuals' => %w[show],
              'features' => %w[index], 'pricing' => %w[index] }.freeze
  CONTACT_URL = 'https://www.jedaeroweb.co.kr/contacts'.freeze
  OG_LOCALES = { 'ko' => 'ko_KR', 'en' => 'en_US', 'zh-CN' => 'zh_CN' }.freeze
  PLAN_PRICES = { 'free' => 0, 'special' => 30_000, 'premium' => 50_000 }.freeze

  def seo_indexed?
    !user_signed_in? && INDEXED[controller_path]&.include?(action_name)
  end

  # 화면 이름 - 서비스 이름. 첫 화면은 검색 결과에 맞춘 제목을 통째로 정한다(:full_title).
  def seo_title
    content_for(:full_title) || [content_for(:title), t(:title)].compact_blank.join(' - ')
  end

  def seo_description
    content_for(:description) || t('front.lead')
  end

  # 언어마다 하나인 대표 주소. plan 같은 다른 조건은 뺀다. 기본 언어는 locale 을 붙이지 않는다.
  def seo_url(locale = I18n.locale)
    SeoHelper.address(request.path, locale)
  end

  # 사이트맵(config/sitemap.rb)도 같이 쓴다.
  def self.address(path, locale)
    query = "?locale=#{locale}" unless locale.to_s == I18n.default_locale.to_s
    "#{SITE_URL}#{path}#{query}"
  end

  def seo_image
    "#{SITE_URL}/images/og/#{I18n.locale}.png"
  end

  # 검색엔진이 읽는 상품 설명(schema.org)
  def software_json_ld
    data = {
      '@context': 'https://schema.org', '@type': 'SoftwareApplication', name: t(:title), url: seo_url, image: seo_image,
      description: t('front.lead'), applicationCategory: 'BusinessApplication', operatingSystem: 'Web', inLanguage: I18n.locale,
      featureList: t('front.features').values.map { |feature| feature[:title] },
      offers: PLAN_PRICES.map { |plan, price| { '@type': 'Offer', name: t("plans.names.#{plan}"), price: price, priceCurrency: 'KRW' } },
      publisher: { '@type': 'Organization', name: t('footer.company'), url: 'https://www.jedaeroweb.co.kr' }
    }
    json_ld(data)
  end

  # 검색 결과에 주소 대신 "홈 > 화면 이름"으로 나온다.
  def breadcrumb_json_ld(title)
    items = [[t('support.menu.home'), SeoHelper.address(root_path, I18n.locale)], [title, seo_url]]
    json_ld('@context': 'https://schema.org', '@type': 'BreadcrumbList',
            itemListElement: items.map.with_index(1) { |(name, url), position| { '@type': 'ListItem', position: position, name: name, item: url } })
  end

  # faqs: { 이름 => { q: 질문, a: 답 } }
  def faq_json_ld(faqs)
    json_ld('@context': 'https://schema.org', '@type': 'FAQPage', inLanguage: I18n.locale,
            mainEntity: faqs.values.map { |faq| { '@type': 'Question', name: faq[:q], acceptedAnswer: { '@type': 'Answer', text: faq[:a] } } })
  end

  private

  def json_ld(data)
    tag.script(json_escape(data.to_json).html_safe, type: 'application/ld+json')
  end
end
