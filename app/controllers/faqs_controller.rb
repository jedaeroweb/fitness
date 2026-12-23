# 고객지원 > 자주 묻는 질문. 내용은 config/locales/support.*.yml 의 faq 에 있다.
class FaqsController < ApplicationController
  # GET /faqs?category=usage
  def index
    @categories = t('faq.categories')
    @category = params[:category].to_s.to_sym if @categories.key?(params[:category].to_s.to_sym)
    @faqs = (@category ? @categories.slice(@category) : @categories).values.map { |category| category[:items] }.reduce(:merge)
  end
end
