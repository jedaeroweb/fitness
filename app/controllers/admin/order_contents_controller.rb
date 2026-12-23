# 회원 > 수강, 락커대여의 메모 팝업. 주문마다 메모는 하나이고, 수강이나 대여를 등록하거나 고칠 때 적는 메모와 같은 것이다.
class Admin::OrderContentsController < Admin::AdminController
  PAGES = %i[enroll_page locker_rental_page].freeze

  before_action :set_order_content, only: [:show, :edit, :update, :destroy]
  helper_method :list_path, :page_params

  # GET /order_contents/new?order_id=1
  def new
    order = branch_orders.find(params[:order_id])
    return redirect_to(admin_order_content_path(order.order_content, params.permit(:popup, *PAGES))) if order.order_content

    @order_content = OrderContent.new(order: order)
  end

  # GET /order_contents/1
  def show
  end

  # GET /order_contents/1/edit
  def edit
  end

  # POST /order_contents
  def create
    order = branch_orders.find(params.require(:order_content)[:order_id])
    # 그 사이 다른 직원이 적은 메모를 덮어쓰지 않는다.
    @order_content = order.order_content
    return redirect_to(list_path, alert: t('memos.exists')) if @order_content

    @order_content = OrderContent.new(order: order, content: order_content_params[:content])
    if @order_content.save
      redirect_to list_path, notice: t(:message_success_create)
    else
      render :new, status: :unprocessable_entity
    end
  end

  # PATCH/PUT /order_contents/1
  def update
    if @order_content.update(order_content_params)
      redirect_to list_path, notice: t(:message_success_update)
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # DELETE /order_contents/1
  def destroy
    @order_content.destroy!
    redirect_to list_path, status: :see_other, notice: t(:message_success_delete)
  end

  private

  # 보고 있던 쪽으로 돌아간다.
  def list_path
    order = @order_content.order
    order.locker_rentals.any? ? admin_home_locker_rentals_path(order.user_id, page_params) : admin_home_enrolls_path(order.user_id, page_params)
  end

  def page_params
    params.permit(*PAGES).to_h.symbolize_keys.compact_blank
  end

  def branch_orders
    Order.where(branch_id: session[:branch_id], enable: true)
  end

  def set_order_content
    @order_content = OrderContent.joins(:order).merge(branch_orders).readonly(false).find(params[:id])
  end

  # Only allow a list of trusted parameters through.
  def order_content_params
    params.require(:order_content).permit(:content)
  end
end
