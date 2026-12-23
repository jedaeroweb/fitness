# 설정의 "회사정보". 최고관리자가 자기 회사의 이름과 이미지를 바꾼다.
class Admin::CompanyController < Admin::AdminController
  skip_load_and_authorize_resource
  before_action -> { authorize! :manage, Company }
  before_action :set_company

  # GET /admin/company
  def show
  end

  # GET /admin/company/edit
  def edit
  end

  # PATCH /admin/company
  def update
    if @company.update_info(**company_params.to_h.symbolize_keys)
      redirect_to admin_company_path, status: :see_other, notice: t(:message_success_update)
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  # 저장에 실패했을 때 고치던 이름이 왼쪽 메뉴에 나오지 않게 @current_branch.company 와 따로 읽는다.
  def set_company
    @company = Company.find(@current_branch.company_id)
  end

  def company_params
    params.require(:company).permit(:title, :picture, :remove_picture)
  end
end
