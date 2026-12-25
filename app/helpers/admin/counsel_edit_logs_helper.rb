module Admin::CounselEditLogsHelper
  # 이력에 저장된 값을 화면에 보일 말로 바꾼다.
  def counsel_edit_log_value(field, value, admin_names)
    return t('counsels.not_inserted') if value.blank?

    case field
    when 'admin_id', 'manager_id' then admin_names[value.to_i] || value
    when 'complete' then t(value == 'true' ? 'counsels.complete' : 'counsels.processing')
    when 'counsel_type' then t("counsels.types.#{value}", default: value)
    when 'question_course' then t("counsels.question_courses.#{value}", default: value)
    when 'registered_date' then (date = Counsel.parse_date(value)) ? get_dt_format(date) : value
    when 'user_phone' then add_hyphen(value)
    when 'content' then simple_format(h(value))
    else value
    end
  end

  # 상담한 회원이나 방문자의 이름. 지웠으면 "삭제된 회원"
  def counsel_edit_log_person(log)
    counsel = log.counsel
    return link_to(counsel.user.name, admin_user_path(counsel.user)) if counsel.user

    counsel.temp_user ? link_to(counsel.temp_user.name, admin_temp_user_path(counsel.temp_user)) : t('counsels.deleted_user')
  end
end
