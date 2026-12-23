module Admin::LockerRentalsHelper
  LOCKER_STATUS_COLORS = { await: 'secondary', using: 'success', expired: 'warning', breakdown: 'danger', reserved: 'info', ended: 'secondary' }.freeze

  def locker_status_color(status)
    LOCKER_STATUS_COLORS.fetch(status)
  end

  # 번호 선택 칸의 <option> 목록. 쓸 수 없는 번호는 이유를 붙여 막아둔다.
  def locker_no_options(locker, from, to, except: nil, selected: nil)
    unavailable = locker.unavailable_numbers(from, to, except: except)
    blank = locker.use_not_set? ? [t('locker_rentals.not_set'), 0] : [t('locker_rentals.select_no'), '']
    numbers = locker.numbers.map do |no|
      reason = unavailable[no]
      [reason ? "#{no}(#{t("locker_rentals.unavailable.#{reason}")})" : no, no, { disabled: reason.present? }]
    end
    options_for_select([blank, *numbers], selected)
  end

  def locker_price(amount)
    amount.to_i.zero? ? t('locker_rentals.free') : number_to_currency(amount)
  end
end
