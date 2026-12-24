require 'test_helper'

# 기능, 요금 소개
class IntroTest < ActionDispatch::IntegrationTest
  test 'the features page explains every feature of the landing page' do
    names = I18n.t('front.features', locale: :ko).keys
    assert_equal names, FeaturesController::FEATURES.keys
    get root_path
    assert_select '#features a[href=?]', features_path
    get features_path
    assert_equal names.map { |name| "feature-#{name}" }, css_select('.manual-section').pluck('id')
    css_select('.feature-links a').pluck('href').each { |href| assert_select href, 1 }
    assert_select '.feature-points li', names.size * 4
    assert_select '.site-header a.active', '기능'
    assert_equal %w[홈 기능], css_select('.breadcrumb-item').map(&:text)
  end

  test 'the pricing page explains and compares the plans of the landing page' do
    get root_path
    assert_select '#pricing a[href=?]', pricing_path
    cards = css_select('.plans .price').map(&:text)
    get pricing_path
    assert_equal cards, css_select('.plans .price').map(&:text)
    assert_equal ServiceLevel::PLANS.values.map { |plan| "plan-#{plan}" }, css_select('.plan-details section').pluck('id')
    assert_select '.plan-table tbody tr', PricingController::COMPARISON.size + 2
    assert_select('.plan-table tbody tr') { |rows| rows.each { |row| assert_equal 3, row.css('td').size } }
    assert_equal SeoHelper::PLAN_PRICES.values, css_select('.plan-table tbody tr:first-child td').map { |cell| cell.text.delete('^0-9').to_i }
    assert_select '.faq-list details', PricingController::QUESTIONS.size
    assert_select '.site-header a.active', '요금'
  end
end
