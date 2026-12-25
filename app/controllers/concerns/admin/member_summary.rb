# 회원 기본정보 화면 아래의 요약정보(메모, 수강, PT, 결제, 락커, 입출입, 운동복)
module Admin::MemberSummary
  extend ActiveSupport::Concern

  SUMMARY_ROWS = 5

  private

  def set_member_summary
    memos = UserContent.where(user_id: @user, enable: true)
    @memo_count = memos.count
    @memos = memos.order(id: :desc)
    return unless @user

    # 끝나지 않은 수강만. PT 는 횟수로 신청한 수강이다.
    enrolls = Enroll.for_branch(session[:branch_id]).where(orders: { user_id: @user }).open_on(Date.current)
                    .preload(enroll_trainer: :admin, order: { order_products: { product: :product_category } }).order(start_datetime: :desc, id: :desc)
    @summary_enrolls = enrolls.where.not(period_type_id: Course::COUNT).limit(SUMMARY_ROWS)
    @summary_pts = enrolls.counted.limit(SUMMARY_ROWS)
    @summary_accounts = member_accounts.limit(SUMMARY_ROWS)

    @summary_rentals = LockerRental.for_branch(session[:branch_id]).where(orders: { user_id: @user }).open_on(Date.current)
                                   .preload(:order, locker: :product).order(:start_datetime, :id).to_a
    @summary_wears = SportsWearRental.joins(:order).where(enable: true, end_datetime: Time.current.., orders: { user_id: @user, branch_id: session[:branch_id], enable: true })
                                     .preload(:order).order(:start_datetime, :id).to_a
    check_ins = CheckIn.where(branch_id: session[:branch_id], user_id: @user, enable: true)
    @check_in_count = check_ins.count
    @last_check_in = check_ins.maximum(:in_time)
  end

  def member_accounts
    Account.where(branch_id: session[:branch_id], user_id: @user, enable: true).preload(:account_category, :products, :account_payments)
           .order(transaction_date: :desc, id: :desc)
  end
end
