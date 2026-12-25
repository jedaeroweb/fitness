# 락커 하나의 번호별 현황판
class LockerBoard
  STATUSES = %i[await using expired breakdown].freeze
  Cell = Struct.new(:no, :status, :rental, :reservations, :breakdown)
  # 목록형의 한 줄. 번호가 미정인 대여는 cell 이 없다.
  Row = Struct.new(:status, :rental, :cell)

  attr_reader :cells, :unassigned

  def initialize(locker)
    rentals = locker.locker_rentals.active.includes(order: { order_ends: {}, user: { user_fc: :admin } }).order(:start_datetime, :id).to_a
    # 번호가 미정이거나, 락커 수를 줄여서 현황판에 자리가 없는 대여
    @unassigned, assigned = rentals.partition { |rental| rental.no.nil? || !locker.numbers.cover?(rental.no) }
    by_no = assigned.group_by(&:no)
    breakdowns = locker.locker_breakdowns.index_by(&:no)
    @cells = locker.numbers.map { |no| build_cell(no, by_no.fetch(no, []).group_by(&:status), breakdowns[no]) }
  end

  def counts
    @counts ||= STATUSES.index_with { |status| cells.count { |cell| cell.status == status } }
  end

  # 고른 상태를 맨 앞으로 보낸다. 고르지 않았으면 번호 순서 그대로다.
  def sorted(status)
    first, rest = cells.partition { |cell| cell.status.to_s == status }
    first + rest
  end

  def cell(no)
    cells.find { |cell| cell.no == no }
  end

  # 번호마다 한 줄, 예약은 그 번호 아래에 한 줄씩, 자리가 없는 대여는 맨 뒤에 둔다.
  def rows
    numbered = cells.flat_map { |cell| [Row.new(cell.status, cell.rental, cell), *cell.reservations.map { |rental| Row.new(:reserved, rental, cell) }] }
    numbered + unassigned.map { |rental| Row.new(rental.status, rental, nil) }
  end

  private

  def build_cell(no, rentals, breakdown)
    rental = rentals[:using]&.last || rentals[:expired]&.max_by(&:end_datetime)
    status = breakdown ? :breakdown : (rental&.status || :await)
    Cell.new(no, status, rental, rentals.fetch(:reserved, []), breakdown)
  end
end
