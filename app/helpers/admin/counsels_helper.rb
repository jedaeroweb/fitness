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

  # 회원이나 비회원의 화면으로 가는 이름
  def counsel_person_link(counsel)
    if counsel.user
      link_to counsel.user.name, admin_user_path(counsel.user)
    elsif counsel.temp_user
      link_to counsel.temp_user.name, admin_temp_user_path(counsel.temp_user)
    else
      t('counsels.deleted_user')
    end
  end

  def counsel_value(value)
    value.presence || tag.span(t('counsels.not_inserted'), class: 'text-warning')
  end
end
