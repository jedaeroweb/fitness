module Admin::PeopleHelper
  # "♀ 여 · 31세". 입력된 것만 보여준다.
  def person_summary(person)
    return if person.nil?

    gender = safe_join([gender_icon(person.gender), t(person.gender ? :male : :female)]) unless person.gender.nil?
    safe_join([gender, (t(:age, count: age_of(person.birthday)) if person.birthday)].compact, ' · ')
  end

  # 성별 글자 앞의 ♂, ♀. 아이콘 글꼴에 없어서 그림으로 넣는다. 성별이 없으면 nil
  GENDER_ICONS = { true => ['male', 'M14 4h6v6M20 4l-6.5 6.5M15 15a6 6 0 1 1-12 0a6 6 0 0 1 12 0'], false => ['female', 'M12 15v7M8.5 19h7M18 9a6 6 0 1 1-12 0a6 6 0 0 1 12 0'] }.freeze

  def gender_icon(gender)
    name, path = GENDER_ICONS[gender]
    return if name.nil?

    tag.svg tag.path(d: path), class: "gender-icon #{name}", viewBox: '0 0 24 24', 'aria-hidden': true
  end

  # 만 나이
  def age_of(birthday)
    today = Date.current
    today.year - birthday.year - (today.strftime('%m%d') < birthday.strftime('%m%d') ? 1 : 0)
  end

  # 삭제하기 전에 묻는 말. 쓰고 있는 락커가 있으면 같이 알린다.
  def delete_user_confirm(user)
    renting = LockerRental.active.where(orders: { user_id: user.id }).exists?
    [t('people.delete_user_confirm', name: user.name), (t('people.delete_user_locker') if renting)].compact.join("\n\n")
  end

  # 정보 카드에서 바로 고칠 수 있는 회원인지
  def member_editable?(user)
    user.enable? && user.branch_id == session[:branch_id] && can?(:update, user)
  end

  # 정보 카드에 보이는 값. 없으면 nil
  def member_field_text(field)
    value = field.value
    case value
    when Date then get_dt_format(value)
    when ApplicationRecord, EmployeeField::Choice then member_option_text(value)
    when Float then "#{body_number(value)}%" # 수당
    else field.key == 'phone' ? add_hyphen(value.presence) : value.presence
    end
  end

  def member_option_text(option)
    option.is_a?(Admin) ? option.name : option.title
  end

  # 정보 카드의 항목 하나. 값이 없으면 흐리게 "입력안됨"
  def info_item(label, value)
    tag.div { tag.dt(label) + tag.dd(value.presence || t(:not_inserted), class: ('empty' if value.blank?)) }
  end

  # 회원, 직원 화면의 탭 하나. actions 는 이 탭에 속하는 화면
  def person_tab(icon, label, path, *actions)
    active = actions.include?(action_name)
    tag.li do
      link_to path, class: ('active' if active), 'aria-current': ('page' if active) do
        tag.i(icon, class: 'material-icons', 'aria-hidden': true) + tag.span(label)
      end
    end
  end

  # 회원 화면의 탭을 볼 수 있는지
  def can_read_tab?(name)
    can?(:read, Admin::HomeController::TABS.fetch(name).constantize)
  end

  # 키, 몸무게. 175.0 은 175 로 보여준다.
  def body_number(value)
    number_with_precision(value, precision: 1, strip_insignificant_zeros: true)
  end

  # 카드 제목 오른쪽의 아이콘 버튼
  def card_tool(icon, label, path, **options)
    link_to tag.i(icon, class: 'material-icons', 'aria-hidden': true), path, title: label, 'aria-label': label, **options
  end
end
