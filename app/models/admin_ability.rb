class AdminAbility
  include CanCan::Ability

  # branch 는 지금 보고 있는 지점. 지점을 옮겼으면 직원의 소속과 다르다.
  def initialize(admin, branch = admin&.branch)
    if admin
      can :read, [Order]
      if admin.role? :super_administrator
        can :manage, :all
      elsif admin.role? :administrator
        can :manage, :all
        cannot :read, [Company]
        cannot :create, [Company]
        cannot :edit, [Company]
        cannot :delete, [Company]
      elsif admin.role? :sub_administrator
        can :manage, :all
        cannot :read, [Company]
        cannot :create, [Company, Branch]
        cannot :edit, [Company, Branch]
        cannot :delete, [Company, Branch]
      elsif admin.role? :operator
        can :manage, :all
        cannot :read, [Company, Branch]
        cannot :create, [Company, Branch, Group, ProductCategory, LockerCategory, CourseCategory]
        cannot :edit, [Company, Branch, Group, ProductCategory, LockerCategory, CourseCategory]
        cannot :delete, [Company, Branch, Group, ProductCategory, LockerCategory, CourseCategory]
      elsif admin.role? :sub_operator
        can :manage, :all
        cannot :read, [Company, Branch, Group, ProductCategory, LockerCategory, CourseCategory, Product]
        cannot :create, [Company, Branch, Admin, Group, ProductCategory, LockerCategory, CourseCategory, Product]
        cannot :edit, [Company, Branch, Admin, Group, ProductCategory, LockerCategory, CourseCategory, Product, Order, Account]
        cannot :delete, [Company, Branch, Admin, Group, ProductCategory, LockerCategory, CourseCategory, Product, Order, Account]
      elsif admin.role? :reader
        can :read, :all
        cannot :read, [Branch, Admin, Group, ProductCategory, LockerCategory, CourseCategory, CounselEditLog]
      end

      # 그룹은 그룹을 쓰는 지점에서, 그룹을 볼 수 있는 직원만 쓴다.
      cannot :manage, Group unless branch&.use_groups? && can?(:read, Group) && !admin.role?(:reader)

      # 회사정보는 최고관리자만 고친다.
      cannot :manage, Company unless admin.role?(:super_administrator)

      # 왼쪽 "설정" 메뉴의 화면
      cannot :manage, [Branch, Job, VisitRoute] unless admin.settings_manager?

      # 직업, 방문경로는 모든 회사가 같이 쓰므로 누구나 가입할 수 있는 무료 회사는 바꿀 수 없다.
      cannot :manage, [Job, VisitRoute] if admin.branch.company.service_level_id == ServiceLevel::FREE_ID

      # 상담수정기록은 관리자 이상만 지울 수 있다.
      cannot :destroy, CounselEditLog unless admin.role?(:super_administrator) || admin.role?(:administrator)
    else
      cannot :manage, :all
    end
  end
end
