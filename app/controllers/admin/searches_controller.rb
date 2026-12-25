class Admin::SearchesController < Admin::AdminController
  include Admin::ListType

  SEARCH_PARAMS = %i[search_type user_type fc trainer course_id locker_id rent_option payment_id search_status start_date end_date date_p
                     reference_date include_reserved search_field search_word mine birthday_search_type start_birthday end_birthday
                     include_year birthday_year birthday_month].freeze

  helper_method :search_params, :searched?

  # GET /searches
  # 아직 조건으로 거르지 않고 직원을 뺀 지점의 모든 회원을 보여준다.
  def index
    set_per_page
    @users = User.members.where(branch_id: session[:branch_id], enable: true)
                 .preload(:user_picture, user_fc: :admin, user_trainer: :admin).order(id: :desc).page(params[:page]).per(@per_page)
    @user_count = @users.total_count
    @sales = MemberSales.new(session[:branch_id], @users)
    set_options
  end

  private

  def search_params
    @search_params ||= params.permit(*SEARCH_PARAMS).to_h.symbolize_keys.compact_blank
  end

  def searched?
    search_params.any?
  end

  def set_options
    admins = Admin.where(branch_id: session[:branch_id], enable: true).order(:name)
    @fcs = admins.where(is_fc: true)
    @trainers = admins.where(is_trainer: true)
    @courses = Course.joins(:product).preload(product: :product_category).where(products: { branch_id: session[:branch_id], enable: true }).order(:order_no, :product_id)
    @lockers = Locker.for_branch(session[:branch_id])
  end
end
