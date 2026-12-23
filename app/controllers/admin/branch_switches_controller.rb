# 왼쪽 아래의 "지점 이동". 로그인한 동안 session[:branch_id] 만 바꾸고 직원의 소속은 그대로 둔다.
class Admin::BranchSwitchesController < Admin::AdminController
  skip_load_and_authorize_resource

  # PATCH /admin/branch_switch
  def update
    branch = current_admin.switchable_branches.find(params[:branch_id])
    session[:branch_id] = branch.id
    # 보고 있던 회원이나 주문은 옮겨 간 지점에 없으므로 첫 화면으로 보낸다.
    redirect_to admin_root_path, status: :see_other, notice: t('branches.switched', title: branch.title)
  end
end
