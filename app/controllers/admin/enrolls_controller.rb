class Admin::EnrollsController < Admin::AdminController
  include Admin::MemberPicker
  include Admin::SaleEnding
  include Admin::ListType

  before_action :set_enroll, only: [:edit, :update]
  before_action :set_members, only: [:new, :create]
  before_action :set_options, only: [:new, :create, :edit, :update]

  # GET /enrolls
  def index
    set_list_type('list')
    set_per_page
    set_categories
    scope = @category ? branch_enrolls.in_category(@category == 'none' ? nil : @category) : branch_enrolls
    @enrolls = scope.preload(:enroll_trainer, order: [:user, :order_ends, { order_products: :product }]).order(id: :desc).page(params[:page]).per(@per_page)
    @enroll_count = @enrolls.total_count
  end

  # GET /enrolls/new?user_id=1&course_id=1&trainer_id=1
  def new
    course = @courses.find { |c| c.id == params[:course_id].to_i }
    user = branch_users.find_by(id: params[:user_id])
    picked_trainer = @trainers.find { |trainer| trainer.id == params[:trainer_id].to_i }
    trainer = picked_trainer || @trainers.find { |t| t.id == user&.user_trainer&.admin_id }
    @enroll = Enroll.new(user_id: user&.id, course_id: course&.id, quantity: course&.default_period || 1, period_type_id: course&.period_type_id || 1, start_date: Date.current, transaction_date: Date.current,
                         trainer_id: trainer&.id)
    @enroll.end_date = @enroll.period_end
    @enroll.price = course ? course.product.price * course.default_quantity : 0
    # 주소로 정해진 과목과 강사는 폼에서 <select> 대신 글자로 보여준다.
    @picked = { course: (helpers.course_label(course) if course), trainer: picked_trainer&.name }
  end

  # GET /enrolls/1/edit
  def edit
    @enroll.load_sale
  end

  # POST /enrolls
  def create
    @enroll = Enroll.new(enroll_params)

    if @enroll.save_sale(session[:branch_id])
      redirect_to member_path || admin_enrolls_path(category: shown_category), notice: t('enrolls.messages.enrolled')
    else
      render :new, status: :unprocessable_entity
    end
  end

  # PATCH/PUT /enrolls/1
  def update
    @enroll.load_sale.assign_attributes(enroll_params.except(:user_id, :course_id))

    if @enroll.save_sale(session[:branch_id])
      redirect_to member_path || admin_enrolls_path, notice: t(:message_success_update)
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  # 회원 쪽 화면에서 왔으면(member) 그 회원의 수강으로 돌아간다. 아니면 nil 이고 수강 목록으로 간다.
  def member_path
    admin_home_enrolls_path(@enroll.order.user_id) if params[:member].present? && @enroll.order.user_id
  end

  # 수강 목록을 한 분류만 보고 있었으면, 방금 신청한 수강이 보이게 그 과목의 분류로 옮긴다.
  def shown_category
    set_categories
    @enroll.course.product.product_category_id || 'none' if @category
  end

  def branch_sales
    branch_enrolls
  end

  def ended_path
    url_for_back
  end

  def branch_enrolls
    Enroll.for_branch(session[:branch_id])
  end

  # 과목 분류 탭: 과목이나 수강 기록이 있는 분류만 보여준다. 고른 분류는 쿠키에 적어 두고 다음에도 쓴다.
  def set_categories
    @category_counts = Enroll.category_counts(branch_enrolls)
    ids = @category_counts.keys | Course.for_branch(session[:branch_id]).pluck('products.product_category_id')
    @categories = ProductCategory.where(id: ids.compact, branch_id: session[:branch_id]).order(:order_no, :id).to_a

    choices = @categories.map { |category| category.id.to_s }
    choices << 'none' if @category_counts.key?(nil)
    cookies.permanent[:enroll_category] = { value: params[:category], same_site: :lax } if params[:category].in?(['all', *choices])
    @category = cookies[:enroll_category].presence_in(choices)
  end

  def set_enroll
    @enroll = branch_enrolls.not_ended.readonly(false).find(params[:id])
  end

  def set_options
    @courses = Course.joins(:product).preload(:product).where(enable: true, products: { branch_id: session[:branch_id], enable: true }).order(:order_no, :product_id).to_a
    @trainers = Admin.where(branch_id: session[:branch_id], is_trainer: true, enable: true).order(:name).to_a
  end

  # Only allow a list of trusted parameters through.
  def enroll_params
    params.require(:enroll).permit(:user_id, :course_id, :trainer_id, :quantity, :start_date, :end_date, :price, :payment_method,
                                   :mix_cash, :mix_card, :transaction_date, :content)
  end
end
