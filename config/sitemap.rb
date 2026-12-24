# 사용자 화면의 사이트맵. 배포할 때 public/sitemap.xml 이 만들어진다(config/deploy.rb).
# 직접 만들기: bin/rails sitemap:refresh
SitemapGenerator::Sitemap.default_host = SeoHelper::SITE_URL
SitemapGenerator::Sitemap.compress = false # robots.txt 에 적은 sitemap.xml 로 만든다.

SitemapGenerator::Sitemap.create(include_root: false) do
  # 언어마다 따로 등록하고 서로를 hreflang 으로 가리킨다. 주소는 화면의 canonical(SeoHelper#seo_url)과 같아야 한다.
  # lastmod 를 비우지 않으면 gem 이 배포할 때마다 현재 시각을 넣어 검색엔진이 수정일을 믿지 않게 된다.
  add_page = lambda do |path, **options|
    urls = I18n.available_locales.to_h { |locale| [locale, SeoHelper.address(path, locale)] }
    alternates = urls.map { |locale, url| { href: url, lang: locale } } << { href: urls[I18n.default_locale], lang: 'x-default' }
    urls.each_value { |url| add url.delete_prefix(SeoHelper::SITE_URL), lastmod: nil, alternates: alternates, **options }
  end

  # 새 화면은 SeoHelper::INDEXED 에도 넣어야 검색에 나온다.
  add_page.call root_path, priority: 1.0, changefreq: 'weekly'
  add_page.call new_user_registration_path, priority: 0.9, changefreq: 'monthly'
  add_page.call features_path, priority: 0.9, changefreq: 'monthly'
  add_page.call pricing_path, priority: 0.9, changefreq: 'monthly'
  add_page.call manual_path, priority: 0.8, changefreq: 'monthly'
  add_page.call faqs_path, priority: 0.8, changefreq: 'monthly'
end
