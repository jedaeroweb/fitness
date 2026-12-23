# 회원이 직접 적는 오늘 몸무게
class UserWeightsController < ApplicationController
  load_and_authorize_resource

  # GET /user_weights/new
  def new
  end

  # POST /user_weights
  def create
    @user_weight = current_user.user_weights.new(user_weight_params)

    if @user_weight.save
      redirect_to root_path, status: :see_other, notice: t(:message_success_create)
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def user_weight_params
    params.require(:user_weight).permit(:weight)
  end
end
