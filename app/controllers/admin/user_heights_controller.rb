# 회원의 키. 회원마다 하나만 있고 고치거나 지울 수 있다. 다른 지점의 키는 BranchGuard 가 막는다.
class Admin::UserHeightsController < Admin::AdminController
  include Admin::BodyRecords

  # POST /admin/user_heights
  def create
    @user_height = UserHeight.new(user_height_params.merge(user: find_member(params.require(:user_height)[:user_id])))
    back_to_body(@user_height, @user_height.save, :message_success_create)
  end

  # PATCH /admin/user_heights/1
  def update
    back_to_body(@user_height, @user_height.update(user_height_params), :message_success_update)
  end

  # DELETE /admin/user_heights/1
  def destroy
    back_to_body(@user_height, @user_height.destroy, :message_success_delete)
  end

  private

  def user_height_params
    params.require(:user_height).permit(:height)
  end
end
