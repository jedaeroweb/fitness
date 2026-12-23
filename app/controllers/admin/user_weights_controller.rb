# 회원의 몸무게. 측정할 때마다 추가하고, 잘못 적은 것은 지운다. 다른 지점의 기록은 BranchGuard 가 막는다.
class Admin::UserWeightsController < Admin::AdminController
  include Admin::BodyRecords

  # POST /admin/user_weights
  def create
    @user_weight = UserWeight.new(user_weight_params.merge(user: find_member(params.require(:user_weight)[:user_id])))
    back_to_body(@user_weight, @user_weight.save(context: :measure), :message_success_create)
  end

  # DELETE /admin/user_weights/1
  def destroy
    back_to_body(@user_weight, @user_weight.destroy, :message_success_delete)
  end

  private

  def user_weight_params
    params.require(:user_weight).permit(:weight, :measured_on)
  end
end
