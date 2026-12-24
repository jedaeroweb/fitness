class Admin::ReservationsController < Admin::AdminController
  include Admin::MemberPicker

  VIEWS = %w[day week month].freeze
  PER_PAGE = 10

  before_action :set_reservation, only: [:show, :edit, :update, :destroy, :finish]
  before_action -> { set_members(1) }, only: [:new, :create]
  before_action :check_changeable, only: [:edit, :update]
  helper_method :writable_on?, :can_finish?, :calendar_params, :managers, :usable_enrolls

  # GET /reservations?view=week&date=2026-12-23&trainer=1
  def index
    set_calendar
    list = reservations.on_dates(@dates).order(:start_time, :id)

    respond_to do |format|
      format.html do
        @list = list.preload(:user, :manager).page(params[:page]).per(PER_PAGE)
        if @view == 'month'
          @counts = list.pluck(:start_time).map(&:to_date).tally
        else
          @slots = list.preload(:user, :manager).group_by { |reservation| [reservation.date, reservation.start_time.hour] }
        end
      end
      format.xlsx do
        send_data ReservationExcel.new(list.preload(:user, :manager, enroll: { order: { order_products: :product } })).to_s,
                  filename: "#{t('reservations.list')}_#{@dates.first}.xlsx", type: Mime[:xlsx]
      end
    end
  end

  # GET /reservations/1
  def show
  end

  # GET /reservations/new?date=2026-12-23&time=10:00&manager_id=1&user_id=1
  def new
    manager = managers.find { |admin| admin.id == params[:manager_id].to_i } || (current_admin if current_admin.is_trainer?)
    @reservation = Reservation.new(branch_id: session[:branch_id], user_id: branch_users.find_by(id: params[:user_id])&.id, manager_id: manager&.id,
                                   date: selected_date, time: params[:time].presence_in(helpers.reservation_times) || next_hour)
  end

  # GET /reservations/1/edit
  def edit
  end

  # GET /reservations/enrolls?user_id=1
  # 폼에서 고른 회원이 예약에 쓸 수 있는 PT 수강
  def enrolls
    render partial: 'enrolls', locals: { user_id: branch_users.find_by(id: params[:user_id])&.id, reservation: Reservation.new(manager_id: params[:manager_id]) }
  end

  # POST /reservations
  def create
    @reservation = Reservation.new(reservation_params)
    @reservation.branch_id = session[:branch_id]
    save_reservation(:new, 'reservations.messages.created', push: 'created')
  end

  # PATCH/PUT /reservations/1
  def update
    @reservation.assign_attributes(reservation_params.except(:user_id))
    # 시간이 바뀌었을 때만 회원에게 알린다.
    save_reservation(:edit, :message_success_update, push: ('changed' if @reservation.changed_time?))
  end

  # DELETE /reservations/1
  # 기록은 남기고 숨긴다. 지운 예약의 횟수는 돌아온다.
  def destroy
    return redirect_to(admin_reservation_path(@reservation), alert: t('reservations.messages.closed_date')) unless writable_on?(@reservation.date)

    @reservation.update_columns(enable: false, updated_at: Time.current)
    redirect_to admin_reservations_path(date: @reservation.date), status: :see_other, notice: notify_member(t(:message_success_delete), 'canceled')
  end

  # PATCH /reservations/1/finish?status=complete
  # 완료, 미출석 처리와 되돌리기
  def finish
    raise CanCan::AccessDenied unless can_finish?

    @reservation.finish(params[:status]) if params[:status].in?(Reservation::STATUSES)
    redirect_back_or_to admin_reservation_path(@reservation), status: :see_other, notice: t(:message_success_update)
  end

  private

  def save_reservation(form, message, push: nil)
    @reservation.period_enroll_required = !unlimited?
    @reservation.validate
    @reservation.errors.add(:date, :closed) if @reservation.date && !writable_on?(@reservation.date)

    if @reservation.errors.empty? && @reservation.save_reservation
      flash[:alert] = t('reservations.messages.overlapping') if @reservation.overlapping.exists?
      redirect_to admin_reservations_path(date: @reservation.date), notice: notify_member(t(message), push)
    else
      render form, status: :unprocessable_entity
    end
  end

  # 앱을 쓰는 회원이면 푸시를 보내고, 보낸다는 말을 안내에 붙인다.
  def notify_member(notice, event)
    return notice unless event && ReservationPushJob.notify(@reservation, event, current_admin)

    "#{notice}. #{t('reservations.push.sending')}"
  end

  # 조회 권한만 있는 직원은 FC 가 아니면 자기 예약만 본다.
  def reservations
    scope = Reservation.for_branch(session[:branch_id])
    return scope.where(manager_id: current_admin.id) if own_only?

    @trainer ? scope.where(manager_id: @trainer.id) : scope
  end

  def own_only?
    current_admin.role?(:reader) && !current_admin.is_fc?
  end
  helper_method :own_only?

  def set_calendar
    @view = params[:view].presence_in(VIEWS) || 'day'
    @date = selected_date
    @trainer = trainers.find { |trainer| trainer.id == params[:trainer].to_i } unless own_only?
    @dates = { 'day' => @date..@date, 'week' => @date.all_week, 'month' => @date.all_month }.fetch(@view)
    @previous, @next = @date.public_send(:"prev_#{@view}"), @date.public_send(:"next_#{@view}")
  end

  # 보고 있는 달력을 유지한 주소에 쓰는 값
  def calendar_params(**changes)
    { view: (@view unless @view == 'day'), date: (@date unless @date.today?), trainer: @trainer&.id }.merge(changes).compact
  end

  def selected_date
    Date.iso8601(params[:date].to_s)
  rescue Date::Error
    Date.current
  end

  def next_hour
    format('%02d:00', (Time.current.hour + 1).clamp(Reservation::HOURS.first, Reservation::HOURS.last))
  end

  # 센터관리자까지는 언제든지, 그 밖에는 이번 달부터 쓸 수 있다. 지난달은 매월 10일까지만 열려 있다.
  def writable_on?(date)
    month = Date.current.beginning_of_month
    unlimited? || date >= month || (date >= month.prev_month && Date.current.day <= 10)
  end

  def unlimited?
    current_admin.role?(:super_administrator) || current_admin.role?(:administrator)
  end

  # 완료 처리는 지점관리자까지
  def can_finish?
    unlimited? || current_admin.role?(:sub_administrator)
  end

  # 끝난 예약은 먼저 되돌려야 고칠 수 있다.
  def check_changeable
    return if @reservation.waiting? && writable_on?(@reservation.date)

    redirect_to admin_reservation_path(@reservation), alert: t(@reservation.waiting? ? 'reservations.messages.closed_date' : 'reservations.messages.finished')
  end

  def managers
    @managers ||= Admin.where(branch_id: session[:branch_id], enable: true).order(:name, :id).to_a
  end

  def trainers
    managers.select(&:is_trainer?)
  end
  helper_method :trainers

  # 남은 횟수가 있는 PT 수강. 담당강사가 같은 것, 먼저 신청한 것부터
  def usable_enrolls(user_id, reservation)
    return [] unless user_id

    Enroll.for_branch(session[:branch_id]).counted.where(orders: { user_id: user_id }).preload(enroll_trainer: :admin, order: [:order_end, { order_products: :product }]).order(:id)
          .select { |enroll| (!enroll.ended? || enroll.id == reservation.enroll_id_in_database) && enroll.remaining(except: reservation.id).positive? }
          .sort_by.with_index { |enroll, index| [enroll.enroll_trainer&.admin_id == reservation.manager_id && reservation.manager_id ? 0 : 1, index] }
  end

  # Use callbacks to share common setup or constraints between actions.
  def set_reservation
    @reservation = reservations.find(params[:id])
  end

  # Only allow a list of trusted parameters through.
  def reservation_params
    params.require(:reservation).permit(:user_id, :manager_id, :reservation_type, :enroll_id, :date, :time, :progress_time, :content)
  end
end
