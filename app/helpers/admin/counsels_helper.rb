module Admin::CounselsHelper
  def counsel_type_options
    Counsel::TYPES.map { |type| [t("counsels.types.#{type}"), type] }
  end

  def counsel_question_course_options
    Counsel::QUESTION_COURSES.map { |course| [t("counsels.question_courses.#{course}"), course] }
  end

  def counsel_complete_options
    [[t('counsels.processing'), '0'], [t('counsels.complete'), '1']]
  end

  def counsel_value(value)
    value.presence || tag.span(t('counsels.not_inserted'), class: 'text-warning')
  end
end
