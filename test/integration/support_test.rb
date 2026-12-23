require 'test_helper'

# 고객지원: 자주 묻는 질문과 사용 설명서
class SupportTest < ActionDispatch::IntegrationTest
  test 'questions are listed by category with every answer in the page' do
    categories = I18n.t('faq.categories', locale: :ko)
    all = categories.values.flat_map { |category| category[:items].values }
    get faqs_path
    assert_equal all.pluck(:q), css_select('.faq-list summary').map { |summary| summary.children.first.text }
    assert_equal all.pluck(:a), css_select('.faq-list p').map(&:text)
    data, crumbs = css_select('script[type="application/ld+json"]').map { |script| JSON.parse(script.text) }
    assert_equal ['홈', '자주 묻는 질문 (FAQ)'], crumbs['itemListElement'].pluck('name')
    assert_equal "#{SeoHelper::SITE_URL}/faqs", crumbs['itemListElement'].last['item']
    assert_equal ['FAQPage', all.pluck(:q)], [data['@type'], data['mainEntity'].pluck('name')]
    assert_select '.dropdown-item.active', '자주 묻는 질문'

    get faqs_path(category: 'usage')
    assert_select '.faq-list details', categories[:usage][:items].size
    assert_select '.faq-categories .active', categories[:usage][:name]
    assert_select 'link[rel=canonical][href=?]', "#{SeoHelper::SITE_URL}/faqs"
    get faqs_path(category: 'nothing')
    assert_select '.faq-list details', all.size
  end

  test 'the guide has every step and its contents link to them' do
    assert_equal I18n.t('manual.steps', locale: :ko).keys, ManualsController::STEPS.keys
    get manual_path
    assert_equal ManualsController::STEPS.keys.map { |step| "step-#{step}" }, css_select('.manual-section').pluck('id')
    links = css_select('.manual-toc a, .manual-quick a').pluck('href')
    links.each { |href| assert_select href, 1 }
    assert_select '.translation_missing', 0
  end
end
