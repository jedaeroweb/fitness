require 'test_helper'
require 'test_helpers/admin_setup'

# 사용자 화면은 검색에 잘 나오고, 관리자와 로그인 화면은 나오지 않아야 한다.
class SeoTest < ActionDispatch::IntegrationTest
  include AdminSetup

  SITE = SeoHelper::SITE_URL
  LANGUAGES = Admin::FooterHelper::SITE_LANGUAGES.keys

  test 'indexed pages have their own title, description, address and preview in every language' do
    seen = []
    indexed_paths.each do |path|
      LANGUAGES.each do |locale|
        get path, params: { locale: locale, plan: 'special' }
        url = address(path, locale)
        assert_select 'meta[name=robots]', 0
        assert_select 'h1', 1
        assert_select 'link[rel=canonical][href=?]', url
        assert_select 'meta[property="og:url"][content=?]', url
        assert_equal (LANGUAGES.map { |code| [code, address(path, code)] } << ['x-default', address(path, 'ko')]), css_select('link[rel=alternate]').map { |link| [link['hreflang'], link['href']] }
        title, description = css_select('head title').text, css_select('meta[name=description]').first['content']
        assert_operator title.size, :<=, 65, title
        assert_operator description.size, :<=, 170, description
        image = css_select('meta[property="og:image"]').first['content']
        assert Rails.public_path.join(image.delete_prefix("#{SITE}/")).exist?, image
        seen << title << description
      end
    end
    assert_equal seen.uniq, seen
  end

  test 'the landing page describes the product for search engines' do
    get root_path
    data = JSON.parse(css_select('script[type="application/ld+json"]').text)
    assert_equal ['SoftwareApplication', [0, 30_000, 50_000], 6], [data['@type'], data['offers'].pluck('price'), data['featureList'].size]
    prices = css_select('.plans .price').map { |price| price.text.delete('^0-9').to_i }
    assert_equal prices, data['offers'].pluck('price')
  end

  test 'other pages and the admin are kept out of search' do
    [new_user_session_path, new_user_password_path, trainers_path].each do |path|
      get path
      assert_select 'meta[name=robots][content=noindex]', 1, path
      assert_select 'link[rel=canonical]', 0
    end
    get admin_root_path
    assert_match 'noindex', response.headers['X-Robots-Tag']
    user = create_admin(create_branch('b1'))
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
    get admin_root_path
    assert_match 'noindex', response.headers['X-Robots-Tag']
    get root_path
    assert_select 'meta[name=robots][content=noindex]', 1
  end

  test 'the sitemap lists exactly the indexed pages and robots.txt points to it' do
    assert_equal SeoHelper::INDEXED.values.sum(&:size), indexed_paths.size
    urls = generated_sitemap.xpath('//url')
    urls.first.at('loc').content += '/' # gem 은 첫 화면을 끝의 / 없이 쓴다. 같은 주소다.
    assert_equal indexed_paths.product(LANGUAGES).map { |path, locale| address(path, locale) }.sort, urls.map { |url| url.at('loc').text }.sort
    urls.each do |url|
      get url.at('loc').text.delete_prefix(SITE)
      assert_equal css_select('link[rel=alternate]').map { |link| [link['hreflang'], link['href']] }, url.xpath('link').map { |link| [link['hreflang'], link['href']] }
      assert_nil url.at('lastmod')
    end
    assert_includes Rails.public_path.join('robots.txt').read, "Sitemap: #{SITE}/sitemap.xml"
  end

  test 'an unknown language is ignored' do
    get root_path(locale: 'xx')
    assert_response :success
    assert_select 'html[lang=ko]'
  end

  private

  # config/sitemap.rb 로 임시 폴더에 만들어 본다. public 은 건드리지 않는다.
  def generated_sitemap
    Dir.mktmpdir do |dir|
      SitemapGenerator::Sitemap.reset!
      SitemapGenerator::Sitemap.public_path = dir
      SitemapGenerator.verbose = false
      load Rails.root.join('config/sitemap.rb')
      assert_equal ['sitemap.xml'], Dir.children(dir)
      Nokogiri::XML(File.read("#{dir}/sitemap.xml"), &:strict).remove_namespaces!
    end
  ensure
    SitemapGenerator::Sitemap.reset!
  end

  def indexed_paths = [root_path, new_user_registration_path, faqs_path, manual_path, features_path, pricing_path]

  def address(path, locale) = "#{SITE}#{path}#{"?locale=#{locale}" unless locale == 'ko'}"
end
