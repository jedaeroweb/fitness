# 전체 상품. 과목, 락커, 운동복은 각자의 화면으로 보내고, 어디에도 속하지 않는 일반 상품은 여기서 다룬다.
class Admin::ProductsController < Admin::AdminController
  include Admin::ProductCatalog

  before_action :redirect_to_kind, only: %i[show edit update destroy], if: -> { model_class == Product }

  private

  def model_class
    Product
  end

  # product_params 는 CanCan 이 권한을 볼 때 쓰는 이름이다.
  def product_params
    params.require(:product).permit(*product_attributes[:product_attributes].without(:id))
  end

  def item_params
    product_params
  end

  def redirect_to_kind
    return if @item.sellable == @item
    return head(:not_found) unless request.get? || request.head?

    redirect_to [(:edit if action_name == 'edit'), :admin, @item.sellable].compact
  end
end
