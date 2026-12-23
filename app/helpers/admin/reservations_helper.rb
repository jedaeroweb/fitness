module Admin::ReservationsHelper
  RESERVATION_STATUS_COLORS = { 'waiting' => 'secondary', 'complete' => 'success', 'no_show' => 'danger' }.freeze

  def reservation_status_badge(reservation)
    tag.span t("reservations.statuses.#{reservation.status}"), class: "badge text-bg-#{RESERVATION_STATUS_COLORS.fetch(reservation.status)}"
  end

  def reservation_time(reservation)
    "#{l(reservation.start_time, format: '%H:%M')} ~ #{l(reservation.end_time, format: '%H:%M')}"
  end

  # 30분 간격
  def reservation_times
    Reservation::HOURS.flat_map { |hour| %w[00 30].map { |minute| format('%02d:%s', hour, minute) } }
  end

  # 달력 위의 날짜
  def reservation_period_title(view, dates)
    case view
    when 'month' then l(dates.first, format: :reservation_month)
    when 'week' then "#{l(dates.first, format: :month_day)} ~ #{l(dates.last, format: :month_day)}"
    else "#{dates.first.year}. #{l(dates.first, format: :month_day_weekday)}"
    end
  end

  # 강사를 먼저, 나머지 직원을 다음에 보여준다.
  def reservation_manager_options(managers, selected)
    trainers, others = managers.partition(&:is_trainer?)
    groups = { t('reservations.trainers') => trainers, t('reservations.staff') => others }.reject { |_, list| list.empty? }
    grouped_options_for_select(groups.transform_values { |list| list.map { |admin| [admin.name, admin.id] } }, selected)
  end

  def reservation_enroll_options(enrolls, reservation)
    options = enrolls.map do |enroll|
      text = [enroll.order.order_products.map { |line| line.product.title }.join(', '), t('reservations.remaining', count: enroll.remaining(except: reservation.id)), enroll.enroll_trainer&.admin&.name].compact.join(' · ')
      text += " (#{t('enrolls.statuses.expired')})" if enroll.status == :expired
      [text, enroll.id, { data: { trainer_id: enroll.enroll_trainer&.admin_id } }]
    end
    options_for_select(options, reservation.enroll_id || enrolls.first&.id)
  end
end
