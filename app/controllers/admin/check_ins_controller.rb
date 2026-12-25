class Admin::CheckInsController < Admin::AdminController
  PER_PAGE = 10
  CANDIDATES = 8

  before_action :set_check_in, only: [:show, :destroy]

  # GET /check_ins?date=2026-12-23
  # 하루의 출입목록과 가장 최근에 들어온 회원의 정보
  def index
    @date = selected_date
    set_candidates
    # 회원 검색은 검색 결과 부분만 바꾼다.
    return render partial: 'candidates' if turbo_frame_request_id == 'check_in_candidates'

    set_list
    @check_in = @check_ins.first
    set_member
  end

  # GET /check_ins/1
  # 목록에서 고른 출입기록
  def show
    @date = @check_in.in_time.to_date
    set_candidates
    set_list
    set_member
    render :index
  end

  # 등록은 목록 화면에서 한다.
  def new
    redirect_to admin_check_ins_path
  end

  # POST /check_ins
  def create
    user = User.where(branch_id: session[:branch_id], enable: true).find(params.require(:check_in)[:user_id])
    @check_in = CheckIn.new(check_in_params.merge(user: user, branch_id: session[:branch_id]))
    @check_in.in_time = daily_in_time if daily?

    if @check_in.save
      redirect_to daily? ? admin_check_in_path(@check_in) : list_path, notice: daily? ? t('check_ins.created', name: user.name) : t(:message_success_create)
    else
      redirect_to list_path, alert: @check_in.errors.full_messages.join(', ')
    end
  end

  # DELETE /check_ins/1
  def destroy
    @check_in.destroy!
    redirect_to list_path, status: :see_other, notice: t(:message_success_delete)
  end

  private

  # 출입목록 화면에서 보낸 요청인지. 아니면 회원 화면의 입출입 탭이다.
  def daily?
    params[:from] == 'daily'
  end

  # 등록하거나 지운 기록이 있는 날(회원 화면은 달)로 돌아간다.
  def list_path
    return admin_check_ins_path(date: @check_in.in_time&.to_date || selected_date) if daily?

    admin_home_check_ins_path(@check_in.user_id, month: @check_in.in_time&.strftime('%Y-%m'))
  end

  # 오늘 목록에서는 시간을 보내지 않으므로 지금, 지난 날에는 그날의 적은 시간(HH:MM)
  def daily_in_time
    return Time.current.change(usec: 0) unless params[:check_in].key?(:in_time)

    time = params[:check_in][:in_time].to_s
    Time.zone.parse("#{selected_date} #{time}") if time.match?(/\A([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?\z/)
  end

  def branch_check_ins
    CheckIn.where(branch_id: session[:branch_id], enable: true)
  end

  # 없거나 잘못되었거나 미래면 오늘
  def selected_date
    [Date.iso8601(params[:date].to_s), Date.current].min
  rescue Date::Error
    Date.current
  end

  def set_list
    @check_ins = branch_check_ins.where(in_time: @date.all_day).preload(user: :user_picture).order(in_time: :desc, id: :desc)
                                 .page(params[:page]).per(PER_PAGE)
    @check_in_count = @check_ins.total_count
  end

  # 등록할 회원 검색. 그날 이미 출입했는지, 이용 중인 수강이 있는지도 알려준다.
  def set_candidates
    @search_word = params[:search_word].to_s.strip
    return if @search_word.empty? || cannot?(:create, CheckIn)

    found = User.where(branch_id: session[:branch_id], enable: true).search_person(@search_word).order(:name, :id).preload(:user_picture).limit(CANDIDATES + 1).to_a
    @more_candidates = found.size > CANDIDATES
    @candidates = found.first(CANDIDATES)
    @entered_at = branch_check_ins.where(user_id: @candidates, in_time: @date.all_day).group(:user_id).maximum(:in_time)
    @enrolled_ids = Enroll.for_branch(session[:branch_id]).where(orders: { user_id: @candidates }, start_datetime: ..@date.end_of_day).open_on(@date).distinct.pluck('orders.user_id')
  end

  # 고른 출입기록의 회원정보, 끝나지 않은 수강, 쓰고 있는 락커
  def set_member
    @member = @check_in&.user
    return if @member.nil?

    history = branch_check_ins.where(user_id: @member.id)
    @total_count = history.count
    @previous_time = history.where(in_time: ...@check_in.in_time).maximum(:in_time)
    enrolls = Enroll.for_branch(session[:branch_id]).where(orders: { user_id: @member.id })
    @enrolls = enrolls.open_on(Date.current).preload(enroll_trainer: :admin, order: { order_products: :product }).order(:start_datetime, :id).to_a
    # 시작하기 전에 취소한 수강은 뺀다.
    @last_enroll_end = enrolls.where(end_datetime: ..Time.current).where('end_datetime > start_datetime').maximum(:end_datetime)&.to_date if @enrolls.empty?
    @rentals = LockerRental.for_branch(session[:branch_id]).where(orders: { user_id: @member.id }).preload(locker: :product, order: :order_ends).order(:end_datetime, :id).to_a
  end

  # Use callbacks to share common setup or constraints between actions.
  def set_check_in
    @check_in = CheckIn.where(branch_id: session[:branch_id]).find(params[:id])
  end

  # Only allow a list of trusted parameters through.
  def check_in_params
    params.require(:check_in).permit(:in_time)
  end
end
