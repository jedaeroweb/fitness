class Admin::LockersController < Admin::ProductsController
  include Admin::ProductCatalog

  private

  def model_class
    Locker
  end

  # locker_params 는 CanCan 이 권한을 볼 때 쓰는 이름이다.
  def locker_params
    params.require(:locker).permit(:order_no, :quantity, :start_no, :gender, :use_not_set, **product_attributes)
  end
  alias item_params locker_params
end
