# 예약 목록 엑셀 파일
class ReservationExcel
  COLUMNS = %w[type course manager user start_time progress_time status memo].freeze

  def initialize(reservations)
    @reservations = reservations
  end

  def to_s
    package = Axlsx::Package.new
    package.workbook.add_worksheet(name: text(:list)) do |sheet|
      sheet.add_row(COLUMNS.map { |column| text("columns.#{column}") }, types: :string)
      # 내용이 "="로 시작해도 수식으로 실행되지 않게 한다.
      @reservations.each { |reservation| sheet.add_row(row(reservation), types: :string, escape_formulas: true) }
    end
    package.to_stream.read
  end

  private

  def row(reservation)
    [
      text("types.#{reservation.reservation_type}"),
      reservation.enroll ? reservation.enroll.order.order_products.map { |line| line.product.title }.join(', ') : '-',
      reservation.manager&.name || '-',
      reservation.user.name,
      reservation.start_time.strftime('%Y-%m-%d %H:%M'),
      text(:minutes, count: reservation.progress_time),
      text("statuses.#{reservation.status}"),
      reservation.content || '-'
    ]
  end

  def text(key, **)
    I18n.t(key, scope: :reservations, **)
  end
end
