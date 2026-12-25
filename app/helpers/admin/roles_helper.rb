module Admin::RolesHelper
  # 등급의 이름. 회사가 만든 역할의 이름과 헷갈리지 않게 문구로 따로 둔다.
  def role_rank_name(role)
    t("roles.ranks.#{role}")
  end

  # 목록의 칸이면서 타일의 항목. @people 은 역할마다 직원 수
  def role_facts(role)
    allowed = Permission.of(role, @current_branch.company_id)
    [[t('roles.rank'), role_rank_name(role.role)],
     [t('people.employees'), t('people.count', count: @people[role.id].to_i)],
     [t('roles.features'), role.super? ? t('roles.everything') : t('roles.feature_count', count: allowed.count { |_, actions| actions['read'] }, total: allowed.size)]]
  end

  def role_kind_badge(role)
    tag.span t(role.custom? ? 'roles.custom' : 'roles.default'), class: "badge text-bg-#{role.custom? ? 'primary' : 'secondary'}"
  end
end
