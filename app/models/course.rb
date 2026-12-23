class Course < ApplicationRecord
  include CatalogItem

  # period_types 의 월, 주, 일, 횟수(PT)
  COUNT = 4
  PERIOD_UNITS = { 1 => 'month', 2 => 'week', 3 => 'day', COUNT => 'count' }.freeze

  # 가격은 이 기간(lesson_period 개월/주/일)만큼의 값이다.
  validates :lesson_period, numericality: { only_integer: true, in: 1..200 }
  validates :period_type_id, inclusion: { in: PERIOD_UNITS.keys }

  validates :order_no, numericality: { only_integer: true }

  def period_unit
    PERIOD_UNITS.fetch(period_type_id, 'month')
  end

  # 수강신청에서 처음 보여줄 기간
  def default_period
    lesson_period * default_quantity
  end
end
