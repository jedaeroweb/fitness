class Admin::AdminPicturesController < Admin::AdminController
  guard_params :admin_id
  before_action :set_admin_picture, only: [:show, :destroy]

  # GET /user_content/new
  def new
  end

  # GET /user_content s/1
  # GET /user_content s/1.json
  def show
  end

  # POST /user_contents
  # POST /user_contents.json
  def create
    @admin = Admin.find(admin_picture_params[:admin_id])

    @admin.build_admin_picture unless @admin.admin_picture
    @admin.admin_picture.assign_attributes(admin_picture_params)

    respond_to do |format|
      if @admin.admin_picture.save
        format.turbo_stream
        format.html { redirect_to admin_employee_path(@admin), notice: t('people.photo_uploaded') }
      else
        format.html { render :new }
      end
    end
  end

  def create_b64
    admin = Admin.find(params[:admin_id])

    admin_picture = admin.admin_picture || admin.build_admin_picture
    admin_picture.picture = params[:data_image]

    if admin_picture.save
      render turbo_stream: turbo_stream.replace(
        "admin_profile_photo_#{admin.id}",
        partial: "admin/admins/profile_photo",
        locals: { admin: admin, deletable: true }
      )
    else
      render json: { result: "error", message: t('people.photo_failed') }
    end
  end

  # DELETE /admin_pictures/1
  def destroy
    @admin = @admin_picture.admin
    raise CanCan::AccessDenied unless @admin.editable_by?(current_admin)
    @admin_picture.destroy!
    @admin.reload

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace("admin_profile_photo_#{@admin.id}", partial: 'admin/admins/profile_photo', locals: { admin: @admin, deletable: true })
      end
      format.html { redirect_to admin_employee_path(@admin), status: :see_other, notice: t('people.photo_deleted') }
    end
  end


  private

  # Use callbacks to share common setup or constraints between actions.
  def set_admin_picture
    @admin_picture = AdminPicture.joins(:admin).where(admins: { branch_id: session[:branch_id] }).readonly(false).find(params[:id])
  end

  # Only allow a list of trusted parameters through.
  def admin_picture_params
    params.require(:admin_picture).permit(:admin_id, :picture, :enable)
  end
end
