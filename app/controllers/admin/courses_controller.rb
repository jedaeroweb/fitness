class Admin::CoursesController < Admin::AdminController
  include Admin::ProductCatalog

  private

  def model_class
    Course
  end

  # course_params 는 CanCan 이 권한을 볼 때 쓰는 이름이다.
  def course_params
    params.require(:course).permit(:order_no, :default_quantity, :lesson_period, :period_type_id, **product_attributes)
  end
  alias item_params course_params
end
