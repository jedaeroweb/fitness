# 매출정보의 영업일보
class Admin::AccountsController < Admin::AdminController
  include Admin::ListType
  include Admin::SalesScreen

  # GET /accounts
  def index
    @report = SalesReport.new(session[:branch_id], period)

    respond_to do |format|
      format.html
      format.xlsx { send_excel(t('sales_report.daily_report'), *index_sheets) }
    end
  end

  # GET /accounts/1
  # 상품 하나의 거래 내역. id 는 상품 번호
  def show
    set_per_page
    @product = Product.where(branch_id: session[:branch_id]).find(params[:id])
    list = SalesReport.new(session[:branch_id], period).details(@product, search_params[:in_out])

    respond_to do |format|
      format.html { @accounts = list.page(params[:page]).per(@per_page) }
      format.xlsx { send_excel(@product.title, show_sheet(list)) }
    end
  end

  private

  def extra_params = %i[in_out]

  def index_sheets
    text = ->(*names) { names.map { |name| t(name, scope: :sales_report) } }
    title = helpers.method(:sales_product_title)
    [
      [*text[:total], text[:product, :requests, :count, :cash, :card, :total], @report.rows.map { |row| [title[row.product], row.requests, row.count, row.cash, row.card, row.total] }],
      [*text[:income], text[:product, :count, :cash, :card, :total], @report.rows.map { |row| [title[row.product], *row.income.to_a] }],
      [*text[:refund], text[:product, :count, :cash, :card, :total], @report.refunds.map { |row| [title[row.product], *row.refund.to_a] }]
    ]
  end

  def show_sheet(list)
    header = %i[category user in_out date cash card].map { |name| t(name, scope: :sales_report) }
    [t('sales_report.details'), header, list.map do |account|
      [account.account_category.title, account.user&.name || t('counsels.deleted_user'), t(account.income == 1 ? :income : :outcome, scope: :sales_report), account.transaction_date.to_s, account.cash, account.card]
    end]
  end
end
