module Admin::EnrollsHelper
  ENROLL_STATUS_COLORS = { using: 'success', expired: 'warning', reserved: 'info', ended: 'secondary' }.freeze

  def enroll_status_badge(status)
    tag.span t("enrolls.statuses.#{status}"), class: "badge text-bg-#{ENROLL_STATUS_COLORS.fetch(status)}"
  end

  def course_period(course)
    "#{course.lesson_period}#{t("enrolls.units.#{course.period_unit}")}"
  end

  def course_label(course)
    "#{course.product.title} (#{course_period(course)})"
  end

  # 과목을 고르면 가격을 계산할 수 있게 가격과 기간을 같이 넣는다.
  def course_options(courses, selected)
    options_for_select(courses.map { |c| [course_label(c), c.id, { data: { price: c.product.price, period: c.lesson_period, quantity: c.default_period, unit: c.period_unit, unit_label: t("enrolls.units.#{c.period_unit}") } }] }, selected)
  end
end
