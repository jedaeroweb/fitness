# 왼쪽 "설정" 메뉴의 지점, 직업, 방문경로 화면. 그룹의 폼과 삭제 확인도 같이 쓴다.
module Admin::SettingsHelper
  SETTING_ICONS = { branches: 'store', jobs: 'work', visit_routes: 'directions' }.freeze

  def setting_icon(model)
    model == Group ? 'group' : SETTING_ICONS.fetch(model.model_name.plural.to_sym)
  end

  # "직업 목록", "직업 등록", "직업 수정"
  def setting_t(key, model)
    name = model.model_name.singular
    t(key == :list ? "#{name}_list" : "#{key}_#{name}")
  end

  def setting_title_label(model)
    [Branch, Group].include?(model) ? model.human_attribute_name(:title) : t('catalog.title', name: model.model_name.human)
  end

  # 목록의 칸이면서 상세의 항목. [이름, 값] 의 목록
  def setting_facts(item)
    case item
    when Branch
      [[Branch.human_attribute_name(:phone), add_hyphen(item.phone.presence)],
       [t('people.employees'), t('people.count', count: number_with_delimiter(branch_people(Admin)[item.id].to_i))],
       [t('people.users'), t('people.count', count: number_with_delimiter(branch_people(User)[item.id].to_i))],
       [t('branches.payments'), item.branch_setting&.payment_titles&.join(', ')]]
    else
      [[item.class.human_attribute_name(:description), item.description],
       [item.class.human_attribute_name(:user_additionals_count), t('people.count', count: number_with_delimiter(item.user_additionals_count))]]
    end
  end

  def setting_deletable?(item)
    can?(:destroy, item) && !(item.is_a?(Branch) && own_branch?(item))
  end

  # 삭제하기 전에 묻는 말. 회원이 쓰고 있는 직업, 방문경로면 몇 명인지 같이 알린다.
  def setting_delete_confirm(item)
    return t('branches.delete_confirm', title: item.title) if item.is_a?(Branch)

    used = item.is_a?(Group) ? group_people[item.id].to_i : item.user_additionals_count
    [t('settings.delete_confirm', title: item.title), (t('settings.delete_used', count: used) if used.positive?)].compact.join("\n\n")
  end

  private

  # 그룹마다 지금 있는 회원 수
  def group_people
    @group_people ||= UserGroup.joins(:user, :group).where(users: { enable: true }, groups: { branch_id: session[:branch_id] }).group(:group_id).count
  end

  # 지점마다 지금 있는 직원, 회원 수
  def branch_people(model)
    @branch_people ||= {}
    @branch_people[model] ||= (model == User ? User.members : model).where(enable: true, branch_id: Branch.where(company_id: @current_branch.company_id)).group(:branch_id).count
  end
end
