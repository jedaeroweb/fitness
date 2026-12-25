class Admin::HomeController < Admin::AdminController
  include Admin::PeopleList
  include Admin::MemberSummary

  # 탭마다 볼 수 있어야 하는 자료
  TABS = { enrolls: Enroll, stops: UserStop, locker_rentals: LockerRental, sports_wear_rentals: SportsWearRental, check_ins: CheckIn, accounts: Account,
           body_indexes: UserHeight, memos: UserContent, reservations: Reservation, counsels: Counsel, messages: Message }.stringify_keys.transform_values(&:name).freeze

  skip_load_and_authorize_resource
  before_action :authorize_tab

  def settings

  end

  def index
    common_index

    set_member_summary
  end

  def common_index
    set_user_list

    # 탭 화면(home/memos/4 등)은 주소의 회원을, 첫 화면은 목록의 첫 회원을 보여준다.
    if params[:id].present?
      @user = User.where(branch_id: session[:branch_id], enable: true).find(params[:id])
    else
      @user = @users.first
    end
    @user_additional = UserAdditional.find_by_user_id(@user.id) if @user
  end

  def enrolls
    common_index

    # page 는 왼쪽 회원 목록이 쓴다.
    @enrolls = Enroll.for_branch(session[:branch_id]).where(orders: { user_id: @user }).preload(enroll_trainer: :admin, order: [:order_content, :order_ends, { order_products: :product }])
                     .order(end_datetime: :desc, id: :desc).page(params[:enroll_page]).per(10)
  end

  def locker_rentals
    common_index

    # 종료한 대여도 내역에 남긴다. page 는 왼쪽 회원 목록이 쓴다.
    @locker_rentals = LockerRental.joins(:order).where(enable: true, orders: { user_id: @user, branch_id: session[:branch_id], enable: true })
                                  .preload(locker: :product, order: [:order_content, :order_ends]).order(start_datetime: :desc, id: :desc).page(params[:locker_rental_page]).per(10)
  end

  def stops
    common_index

    # page 는 왼쪽 회원 목록이 쓴다.
    @stops = UserStop.kept.where(user_id: @user).preload(:user_stop_content, orders: [:enrolls, { locker_rentals: { locker: :product }, order_products: :product }])
                     .order(stop_start_date: :desc, id: :desc).page(params[:stop_page]).per(10)
  end

  def sports_wear_rentals
    common_index
  end

  def check_ins
    common_index

    check_ins = CheckIn.where(branch_id: session[:branch_id], user_id: @user, enable: true)
    # page 는 왼쪽 회원 목록이 쓴다.
    # 달력에 보이는 달의 기록만 보여준다.
    @check_in_month = selected_month
    @check_ins = check_ins.where(in_time: @check_in_month.in_time_zone.all_month).order(in_time: :desc, id: :desc).page(params[:check_in_page]).per(10)
    return render(partial: 'check_in_list') if turbo_frame_request?

    # 달력에 표시할 출입한 날
    @check_in_dates = check_ins.pluck(:in_time).map { |time| time.to_date.iso8601 }.uniq

    @check_in = CheckIn.new(in_time: Time.zone.now)
  end

  def accounts
    common_index

    # page 는 왼쪽 회원 목록이 쓴다.
    @accounts = member_accounts.page(params[:account_page]).per(10)
  end

  def body_indexes
    common_index
    return if @user.nil?

    weights = @user.user_weights
    @weight_points = weights.daily_averages
    # page 는 왼쪽 회원 목록이 쓴다.
    @weights = weights.order(created_at: :desc, id: :desc).page(params[:weight_page]).per(10)
  end

  def memos
    common_index

    memos = UserContent.where(user_id: @user, enable: true)
    order_memos = OrderContent.joins(:order).where(enable: true, orders: { user_id: @user, branch_id: session[:branch_id], enable: true })
    @memo_count = memos.count
    @order_memo_count = order_memos.count
    @order_tab = params[:tab] == 'order'
    # page 는 왼쪽 회원 목록이 쓴다.
    @memos = (@order_tab ? order_memos.includes(order: :products) : memos).order(id: :desc).page(params[:memo_page]).per(10)
  end

  def reservations
    common_index

    # page 는 왼쪽 회원 목록이 쓴다.
    @reservations = Reservation.for_branch(session[:branch_id]).where(user_id: @user).preload(:manager, enroll: { order: { order_products: :product } })
                               .order(start_time: :desc, id: :desc).page(params[:reservation_page]).per(10)
  end

  def counsels
    common_index
  end

  def messages
    common_index

    receivers = MessageReceiver.joins(:message).where(user_id: @user, enable: true, messages: { branch_id: session[:branch_id], enable: true })
    @message_count = receivers.count
    # page 는 왼쪽 회원 목록이 쓴다.
    @message_receivers = receivers.preload(message: [:message_send_type, :message_content]).order(message_id: :desc).page(params[:message_page]).per(10)
  end

  private

  # 회원을 볼 수 없는 직원의 첫 화면은 볼 수 있는 첫 메뉴로 한다.
  def authorize_tab
    if action_name == 'index' && cannot?(:read, User)
      path = helpers.main_menu_items.first&.third
      return redirect_to(path) if path
    end
    authorize! :read, User
    authorize! :read, TABS[action_name].constantize if TABS.key?(action_name)
  end

  # month=2026-12 형식. 없거나 잘못되었거나 미래면 이번 달
  def selected_month
    [Date.strptime(params[:month].to_s, '%Y-%m'), Date.current.beginning_of_month].min
  rescue Date::Error
    Date.current.beginning_of_month
  end
end
