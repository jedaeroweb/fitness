# 과목, 락커, 운동복 화면이 같이 쓰는 목록/등록/수정/삭제
# 컨트롤러는 model_class 와 item_params 를 정한다. 화면은 views/admin/catalog
module Admin::ProductCatalog
  extend ActiveSupport::Concern

  PER_PAGE = 100 # 한 화면에서 끌어서 정렬할 수 있게 넉넉히 보여준다.
  LIST_PARAMS = %i[category search_word page].freeze

  included do
    guard_params :product_category_id
    before_action :set_item, only: %i[show edit update destroy move toggle_enable]
    helper_method :model_class, :catalog_params, :cards?
  end

  def index
    remember_list_type
    scope = branch_items.search_title(catalog_params[:search_word])
    @total = scope.count
    @category_counts = scope.reorder(nil).group('products.product_category_id').count
    @categories = branch_categories.where(id: @category_counts.keys.compact)
    scope = scope.where(products: { product_category_id: catalog_params[:category] }) if catalog_params[:category]
    @items = scope.preload(preloads).page(params[:page]).per(PER_PAGE)

    respond_to do |format|
      format.html { render 'admin/catalog/index' }
      format.json { render json: @items }
    end
  end

  def show
    render 'admin/catalog/show'
  end

  def new
    @item = model_class.new
    product_of(@item).product_category_id = catalog_params[:category]
    render_form :new
  end

  def edit
    render_form :edit
  end

  def create
    @item = model_class.new(item_params)
    product_of(@item).branch_id = session[:branch_id]
    @item.order_no = Product.next_order_no(session[:branch_id])
    return render_form(:new, status: :unprocessable_entity) unless @item.save

    redirect_to [:admin, @item], notice: t(:message_success_create), status: :see_other
  end

  def update
    return render_form(:edit, status: :unprocessable_entity) unless @item.update(item_params)

    redirect_to [:admin, @item], notice: t(:message_success_update), status: :see_other
  end

  # 목록에서 끌어 놓은 자리로 옮긴다. after 의 바로 뒤나 before 의 바로 앞
  def move
    authorize! :edit, @item
    after = params[:after].present?
    neighbor = branch_items.find(after ? params[:after] : params[:before])
    Product.move(@item.product, neighbor.product, after: after)
    head :no_content
  end

  # 목록의 사용/미사용 스위치
  def toggle_enable
    authorize! :edit, @item
    @item.update_columns(enable: params[:enable] == '1', updated_at: Time.current)
    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.replace(helpers.dom_id(@item, :enable), partial: 'admin/catalog/enable_switch', locals: { item: @item }) }
      format.html { redirect_to [:admin, model_class], status: :see_other, notice: t(:message_success_update) }
    end
  end

  # 판매 기록이 이 상품을 가리키므로 지우지 않고 상품의 enable 을 꺼서 목록에서 숨긴다.
  def destroy
    if @item.hide
      redirect_to [:admin, model_class], notice: t(:message_success_delete), status: :see_other
    else
      redirect_to [:admin, @item], alert: @item.errors.full_messages.to_sentence, status: :see_other
    end
  end

  private

  def branch_items
    model_class.for_branch(session[:branch_id])
  end

  def product_of(item)
    item.product || item.build_product
  end

  def preloads
    parts = %i[product_category product_content]
    model_class == Product ? parts + %i[course locker sports_wear] : { product: parts }
  end

  def branch_categories
    ProductCategory.where(branch_id: session[:branch_id], enable: true).order(:order_no, :id)
  end

  def set_item
    @item = branch_items.find(params[:id])
  end

  def render_form(action, **options)
    @item.product.build_product_content unless @item.product.product_content
    @categories = branch_categories
    render "admin/catalog/#{action}", **options
  end

  # 목록에서 고른 분류, 검색어, 페이지
  def catalog_params
    @catalog_params ||= params.permit(*LIST_PARAMS).to_h.symbolize_keys.compact_blank
  end

  # 표로 볼지 카드로 볼지는 화면마다 기억한다.
  def remember_list_type
    session[list_type_key] = params[:list_type] if params[:list_type].in?(%w[list module])
  end

  def cards?
    session[list_type_key] == 'module'
  end

  def list_type_key
    "#{model_class.model_name.singular}_list_type"
  end

  def product_attributes
    { product_attributes: [:id, :product_category_id, :title, :price, { product_content_attributes: %i[id content] }] }
  end
end
