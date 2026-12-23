module Admin::SearchesHelper
  def search_options(name)
    t("searches.#{name}").map { |value, label| [label, value.to_s] }
  end

  # 과목분류별로 묶은 과목
  def grouped_course_options(courses, selected)
    groups = courses.group_by { |course| course.product.product_category&.title || t('searches.no_category') }
    grouped_options_for_select(groups.transform_values { |list| list.map { |course| [course.product.title, course.id] } }, selected.to_i)
  end

  # 락커는 "수강중"이 아니라 "사용"
  def sale_status_badge(sale)
    return enroll_status_badge(sale.status) if sale.is_a?(Enroll)

    tag.span t("locker_rentals.statuses.#{sale.status}"), class: "badge text-bg-#{Admin::EnrollsHelper::ENROLL_STATUS_COLORS.fetch(sale.status)}"
  end

  def sale_quantity(sale)
    "#{sale.quantity}#{t("enrolls.units.#{sale.is_a?(Enroll) ? sale.period_unit : 'month'}")}"
  end
end
