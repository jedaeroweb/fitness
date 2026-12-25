class Admin::LockerRentalsController < Admin::AdminController
  include Admin::MemberPicker
  include Admin::SaleEnding
  include Admin::ListType

  before_action :set_locker_rental, only: [:edit, :update, :move, :update_move]
  before_action :set_lockers
  before_action :set_members, only: [:new, :create]

  # GET /locker_rentals?locker_id=1&no=3
  # rental_id 를 주면 예약이나 번호 미정 대여도 고를 수 있다.
  def index
    set_list_type('module')
    set_per_page if list_mode? # 타일형은 현황판이라 모든 번호를 보여준다.
    @rental = branch_rentals.find(params[:rental_id]) if params[:rental_id].present?
    @locker = @rental&.locker || find_locker(params[:locker_id]) || @lockers.first
    return render :no_locker if @locker.nil?

    @board = LockerBoard.new(@locker)
    @cell = @board.cell(@rental ? @rental.no : params[:no].to_i)
    @rental ||= @cell&.rental
    @rows = page_of(@board.rows) if list_mode?
  end

  # GET /locker_rentals/available
  # 기간에 맞춰 고를 수 있는 번호 목록
  def available
    locker = find_locker(params[:locker_id]) or return head(:not_found)
    except = branch_rentals.find(params[:rental_id]) if params[:rental_id].present?
    from, to = Counsel.parse_date(params[:start_date]) || except&.start_date, Counsel.parse_date(params[:end_date]) || except&.end_date
    render json: { price: locker.price, options: helpers.locker_no_options(locker, from, to, except: except) }
  end

  # GET /locker_rentals/new
  # from: 재대여할 때 이어서 빌릴 대여
  def new
    from = branch_rentals.find(params[:from]) if params[:from].present?
    unused = @all_lockers.find { |item| item.id == (params[:locker_id].presence || from&.locker_id).to_i && !item.enable }
    return redirect_to(admin_locker_rentals_path(locker_id: unused.id), alert: t('locker_rentals.messages.unused')) if unused

    locker = find_locker(params[:locker_id]) || from&.locker || @lockers.first
    return redirect_to(admin_locker_rentals_path) if locker.nil?

    no = params[:no].presence&.to_i || from&.no
    @locker_rental = LockerRental.new(locker: locker, no: no, user_id: from&.order&.user_id || params[:user_id], quantity: from&.quantity || 1,
                                      start_date: next_start_date(locker, no, from), transaction_date: Date.current)
    @locker_rental.end_date = @locker_rental.start_date.months_since(@locker_rental.quantity) - 1
    @locker_rental.price = locker.price * @locker_rental.quantity
    @picked = picked_locker(from)
  end

  # GET /locker_rentals/1/edit
  def edit
    @locker_rental.load_sale
  end

  # POST /locker_rentals
  def create
    @locker_rental = LockerRental.new(locker_rental_params)

    if @locker_rental.save_sale(session[:branch_id])
      redirect_to saved_path(@locker_rental), notice: t('locker_rentals.messages.rented')
    else
      render :new, status: :unprocessable_entity
    end
  end

  # PATCH/PUT /locker_rentals/1
  def update
    @locker_rental.load_sale.assign_attributes(locker_rental_params.except(:user_id))

    if @locker_rental.save_sale(session[:branch_id])
      redirect_to saved_path(@locker_rental), notice: t(:message_success_update)
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # GET /locker_rentals/1/move
  def move
  end

  # PATCH /locker_rentals/1/move
  def update_move
    locker = find_locker(params[:locker_id])

    if locker && @locker_rental.move(locker, params[:no].to_i)
      redirect_to board_path(@locker_rental), status: :see_other, notice: t('locker_rentals.messages.moved')
    else
      message = locker ? @locker_rental.errors.full_messages.to_sentence : t('locker_rentals.no_locker')
      redirect_to board_path(@locker_rental.reload), status: :see_other, alert: message
    end
  end

  private

  # 페이지를 고르지 않았으면 고른 번호나 대여가 있는 페이지를 연다.
  def page_of(rows)
    index = rows.index { |row| row.rental == @rental } if @rental
    index ||= rows.index { |row| row.cell == @cell } if @cell
    Kaminari.paginate_array(rows).page(params[:page].presence || index.to_i / @per_page + 1).per(@per_page)
  end

  # 종료한 대여까지
  def branch_sales
    LockerRental.joins(:order).where(enable: true, orders: { enable: true, branch_id: session[:branch_id] })
  end

  def ended_path
    params[:member].present? ? url_for_back : board_path(@sale)
  end

  def branch_rentals
    LockerRental.for_branch(session[:branch_id])
  end

  def set_locker_rental
    @locker_rental = branch_rentals.readonly(false).find(params[:id])
  end

  def set_lockers
    @all_lockers = Locker.for_branch(session[:branch_id]).to_a
    @lockers = @all_lockers.select { |locker| locker.enable || shown_unused.include?(locker.id) }
  end

  # 미사용이어도 보여줄 락커. 현황에서는 아직 빌린 회원이 있는 것, 수정과 이동에서는 지금 쓰는 것
  def shown_unused
    @shown_unused ||= @locker_rental ? [@locker_rental.locker_id] : (action_name.in?(%w[index available]) ? branch_rentals.distinct.pluck(:locker_id) : [])
  end

  # 주소로 정해진 락커와 번호. 폼에서 <select> 대신 글자로 보여준다.
  def picked_locker(from)
    rental = @locker_rental
    return if from.nil? && find_locker(params[:locker_id]).nil?

    free = rental.no && rental.locker.numbers.cover?(rental.no) && !rental.locker.unavailable_numbers(rental.start_date, rental.end_date).key?(rental.no)
    { locker: rental.locker.title, no: (rental.no if free) }
  end

  def find_locker(id)
    @lockers.find { |locker| locker.id == id.to_i }
  end

  # 재대여는 앞 대여에 이어서, 새 대여는 그 번호가 비는 날부터 시작한다.
  def next_start_date(locker, no, from)
    last = no ? locker.locker_rentals.active.where(no: no).maximum(:end_datetime)&.to_date : from&.end_date
    return last + 1 if last && (from || last >= Date.current)

    Date.current
  end

  # 회원 화면에서 왔으면(member) 그 회원의 락커대여로, 아니면 락커 배치도로 돌아간다.
  def saved_path(rental)
    params[:member].present? ? admin_home_locker_rentals_path(rental.order.user_id) : board_path(rental)
  end

  def board_path(rental)
    return admin_locker_rentals_path(locker_id: rental.locker_id) if rental.closed? && rental.no.nil?
    return admin_locker_rentals_path(rental_id: rental.id) if rental.no.nil?

    admin_locker_rentals_path(locker_id: rental.locker_id, no: rental.no, anchor: "locker-#{rental.no}")
  end

  # Only allow a list of trusted parameters through.
  def locker_rental_params
    params.require(:locker_rental).permit(:user_id, :locker_id, :no, :quantity, :start_date, :end_date, :price, :payment_method,
                                          :mix_cash, :mix_card, :transaction_date, :content)
  end
end
