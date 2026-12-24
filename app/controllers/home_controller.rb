class HomeController < ApplicationController
  load_and_authorize_resource except: [:index]

  def index
    return render 'home/index' if !user_signed_in? || demo_session?

    mine = { orders: { user_id: current_user.id } }
    @enrolls = Enroll.joins(:order).where(enable: true, end_date: Date.current.., orders: { enable: true }).where(mine)
                     .preload(:enroll_trainer, order: { order_products: :product }).order(:end_date)
    @locker_rentals = LockerRental.active.where(end_date: Date.current..).where(mine).preload(locker: :product).order(:end_date)
    render 'home/setting'
  end

  def no_auth
  end
end
