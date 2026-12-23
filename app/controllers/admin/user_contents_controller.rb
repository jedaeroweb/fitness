class Admin::UserContentsController < Admin::AdminController
  before_action :set_user_content, only: [:show, :edit, :update, :destroy]

  # GET /user_contents/new?user_id=1
  def new
    @user_content = UserContent.new(user: branch_users.find(params[:user_id]))
  end

  # GET /user_contents/1
  def show
  end

  # GET /user_contents/1/edit
  def edit
  end

  # POST /user_contents
  def create
    @user_content = UserContent.new(user: branch_users.find(params.require(:user_content)[:user_id]), content: user_content_params[:content])

    if @user_content.save
      redirect_to memos_path, notice: t(:message_success_create)
    else
      render :new, status: :unprocessable_entity
    end
  end

  # PATCH/PUT /user_contents/1
  def update
    if @user_content.update(user_content_params)
      redirect_to memos_path, notice: t(:message_success_update)
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # DELETE /user_contents/1
  def destroy
    @user_content.destroy!
    redirect_to memos_path, status: :see_other, notice: t(:message_success_delete)
  end

  private

  def memos_path
    admin_home_memos_path(@user_content.user_id)
  end

  def branch_users
    User.where(branch_id: session[:branch_id], enable: true)
  end

  # Use callbacks to share common setup or constraints between actions.
  def set_user_content
    @user_content = UserContent.joins(:user).where(users: { branch_id: session[:branch_id] }).readonly(false).find(params[:id])
  end

  # Only allow a list of trusted parameters through.
  def user_content_params
    params.require(:user_content).permit(:content)
  end
end
