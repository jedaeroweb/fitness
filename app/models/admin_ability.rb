class AdminAbility
  include CanCan::Ability

  # 권한 하나로 할 수 있는 일. 컨트롤러에 새 동작을 만들면 여기에도 넣는다.
  ACTIONS = {
    'read' => %i[read pick select available],
    'create' => %i[create create_b64 enrolls orders],
    'update' => %i[update field members move update_move finish update_finish change_manager assign_manager toggle_enable],
    'destroy' => %i[destroy delete]
  }.freeze

  # 기능마다 권한을 확인하는 모델
  MODELS = {
    'user' => %w[User TempUser Search], 'group' => %w[Group], 'check_in' => %w[CheckIn], 'body' => %w[UserHeight UserWeight], 'memo' => %w[UserContent OrderContent],
    'enroll' => %w[Enroll UserStop], 'locker_rental' => %w[LockerRental], 'sports_wear_rental' => %w[SportsWearRental], 'order' => %w[Order], 'account' => %w[Account],
    'course' => %w[Course], 'locker' => %w[Locker], 'sports_wear' => %w[SportsWear ProductContent], 'product' => %w[Product],
    'reservation' => %w[Reservation], 'counsel' => %w[Counsel], 'counsel_edit_log' => %w[CounselEditLog],
    'message' => %w[Message MessageContent MessageReceiver PreparedMessage PreparedMessageContent], 'notice' => %w[Notice], 'employee' => %w[Admin]
  }.freeze

  # 등록하고 지우는 것도 그 기능의 수정으로 보는 모델
  PARTS = { 'user' => %w[UserPicture], 'locker_rental' => %w[LockerBreakdown], 'employee' => %w[AdminPicture AdminContent] }.freeze

  # branch 는 지금 보고 있는 지점. 지점을 옮겼으면 직원의 소속과 다르다.
  def initialize(admin, branch = admin&.branch)
    return cannot(:manage, :all) if admin&.role.nil?

    admin.role?(:reader) ? can(:read, :all) : can(:manage, :all)
    apply(Permission.of(admin, admin.branch.company_id)) unless admin.role.super?

    # 그룹은 그룹을 쓰는 지점에서만 쓴다.
    cannot :manage, Group unless branch&.use_groups?

    # 회사정보와 역할, 권한은 최고관리자만 고친다.
    cannot :manage, [Company, Role, Permission] unless admin.role.super?

    # 수정요청은 누구나 보내고 최고관리자만 본다.
    cannot :manage, ErrorReport
    can :create, ErrorReport
    can :read, ErrorReport if admin.role.super?

    # 왼쪽 "설정" 메뉴의 화면
    cannot :manage, [Branch, Job, VisitRoute] unless admin.settings_manager?

    # 직업, 방문경로는 모든 회사가 같이 쓰므로 누구나 가입할 수 있는 무료 회사는 바꿀 수 없다.
    cannot :manage, [Job, VisitRoute] if admin.branch.company.service_level_id == ServiceLevel::FREE_ID

    # 회원 검색은 무료 등급에서 쓸 수 없다.
    cannot :manage, Search if admin.branch.company.service_level_id == ServiceLevel::FREE_ID

    # 분류는 지점관리자까지 다룬다.
    cannot :manage, [ProductCategory, LockerCategory, CourseCategory] if admin.role.rank > Role::RANKS.index('sub_administrator')
  end

  private

  def apply(permissions)
    permissions.each do |feature, allowed|
      models = MODELS.fetch(feature).map(&:constantize)
      parts = PARTS.fetch(feature, []).map(&:constantize)
      next cannot(:manage, models + parts) unless allowed['read']

      ACTIONS.each { |action, names| allowed[action] ? can(names, models) : cannot(names, models) }
      next if parts.empty?

      can :read, parts
      allowed['update'] ? can(:manage, parts) : cannot(ACTIONS.values_at('create', 'update', 'destroy').flatten, parts)
    end
  end
end
