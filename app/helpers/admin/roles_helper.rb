module Admin::RolesHelper
  # 등급의 이름. 회사가 만든 역할의 이름과 헷갈리지 않게 문구로 따로 둔다.
  def role_rank_name(role)
    t("roles.ranks.#{role}")
  end
end
