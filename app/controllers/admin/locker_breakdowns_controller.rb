class Admin::LockerBreakdownsController < Admin::AdminController
  # GET /locker_breakdowns/new?locker_id=1&no=3
  def new
    @locker = branch_lockers.find(params[:locker_id])
    @locker_breakdown = LockerBreakdown.new(locker: @locker, no: params[:no])
  end

  # POST /locker_breakdowns
  def create
    locker = branch_lockers.find(locker_breakdown_params[:locker_id])
    breakdown = LockerBreakdown.new(locker_breakdown_params)
    message = breakdown.save ? { notice: t('locker_rentals.messages.breakdown_added') } : { alert: breakdown.errors.full_messages.to_sentence }
    redirect_to admin_locker_rentals_path(locker_id: locker.id, no: breakdown.no), status: :see_other, **message
  end

  # DELETE /locker_breakdowns/1
  def destroy
    breakdown = LockerBreakdown.where(locker_id: branch_lockers.pluck(:id)).find(params[:id])
    breakdown.destroy!
    redirect_to admin_locker_rentals_path(locker_id: breakdown.locker_id, no: breakdown.no), status: :see_other, notice: t('locker_rentals.messages.breakdown_removed')
  end

  private

  def branch_lockers
    Locker.for_branch(session[:branch_id])
  end

  def locker_breakdown_params
    params.require(:locker_breakdown).permit(:locker_id, :no, :description)
  end
end
