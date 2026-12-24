# 요금 안내. 내용은 config/locales/intro.*.yml 의 pricing_page 에 있다.
class PricingController < ApplicationController
  # 상품 비교표: 항목 => [무료, Special, Premium]. 회원 수와 요금은 화면에서 따로 넣는다.
  # 검색은 조건으로 거르는 기능이 아직 없다(Admin::SearchesController#index). 만들면 :soon 을 true 로 바꾼다.
  COMPARISON = {
    members: [true, true, true], sales: [true, true, true], lockers: [true, true, true], reservations: [true, true, true],
    counsels: [true, true, true], messages: [true, true, true], staff: [true, true, true],
    branches: [false, true, true], groups: [false, true, true], search: [false, :soon, :soon]
  }.freeze
  # 자주 묻는 질문(faq.categories.start) 중에서 요금에 대한 것
  QUESTIONS = %i[free plans paid upgrade].freeze

  # GET /pricing
  def index
    @faqs = t('faq.categories.start.items').slice(*QUESTIONS)
  end
end
