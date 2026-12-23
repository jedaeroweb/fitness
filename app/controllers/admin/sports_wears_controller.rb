class Admin::SportsWearsController < Admin::ProductsController
  include Admin::ProductCatalog

  private

  def model_class
    SportsWear
  end

  # sports_wear_params 는 CanCan 이 권한을 볼 때 쓰는 이름이다.
  def sports_wear_params
    params.require(:sports_wear).permit(:gender, **product_attributes)
  end
  alias item_params sports_wear_params
end
