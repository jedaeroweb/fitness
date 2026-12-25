# 매출정보의 영업분석 및 회원분석. 기간(기본은 최근 한 달)이나 한 달을 골라서 본다.
class Admin::AnalysisController < Admin::AdminController
  include Admin::SalesScreen

  # GET /analysis
  def index
    @type = search_params[:type] == 'month' ? 'month' : 'period'
    @month = [date_param(:month) || Date.current, Date.current].min.beginning_of_month
    range = @type == 'month' ? @month..@month.end_of_month : period
    @analysis = BusinessAnalysis.new(session[:branch_id], range)
  end

  private

  def extra_params = %i[type month]

  # 끝을 비우면 오늘까지, 처음에는 최근 한 달을 보여준다. 시작을 비우고 "전기간"을 고르면 처음부터
  def search_params
    @search_params ||= super.tap do |search|
      next if search[:date_p] || search[:start_date] || search[:end_date]

      search.merge!(date_p: '30', start_date: Date.current.prev_month.to_s, end_date: Date.current.to_s)
    end
  end

  def period
    super.then { |range| range.begin..(range.end || Date.current) }
  end
end
