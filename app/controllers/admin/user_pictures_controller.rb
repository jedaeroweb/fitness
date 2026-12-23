class Admin::UserPicturesController < Admin::AdminController
  guard_params :user_id
  before_action :set_user_picture, only: [:show, :destroy]


  # GET /user_content/new
  def new
  end

  # POST /user_contents
  # POST /user_contents.json
  def create
    @user = User.find(user_picture_params[:user_id])

    @user.build_user_picture unless @user.user_picture
    @user.user_picture.assign_attributes(user_picture_params)

    respond_to do |format|
      if @user.user_picture.save
        format.turbo_stream
        format.html { redirect_to admin_user_path(@user), notice: t('people.photo_uploaded') }
      else
        format.html { render :new }
      end
    end
  end

  def create_b64
    user = User.find(params[:user_id])

    user_picture = user.user_picture || user.build_user_picture
    user_picture.picture = params[:data_image]

    if user_picture.save
      render turbo_stream: turbo_stream.replace(
        "user_profile_photo_#{user.id}",
        partial: "admin/users/profile_photo",
        locals: { user: user, deletable: true }
      )
    else
      render json: { result: "error", message: t('people.photo_failed') }
    end
  end


  # GET /user_content s/1
  # GET /user_content s/1.json
  def show
  end

  # DELETE /user_pictures/1
  def destroy
    @user = @user_picture.user
    @user_picture.destroy!
    @user.reload

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace("user_profile_photo_#{@user.id}", partial: 'admin/users/profile_photo', locals: { user: @user, deletable: true })
      end
      format.html { redirect_to admin_user_path(@user), status: :see_other, notice: t('people.photo_deleted') }
    end
  end

  private

  # Use callbacks to share common setup or constraints between actions.
  def set_user_picture
    @user_picture = UserPicture.joins(:user).where(users: { branch_id: session[:branch_id] }).readonly(false).find(params[:id])
  end

  # Only allow a list of trusted parameters through.
  def user_picture_params
    params.require(:user_picture).permit(:user_id, :picture, :enable)
  end
end
