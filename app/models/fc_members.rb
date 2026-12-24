# FC 의 담당회원과 FC 미지정 회원 목록. 수강 상태와 기간으로 찾고, 목록에 보여줄 수강을 고른다.
class FcMembers
  STATUSES = %w[available expired].freeze
  # 가장 긴 수강의 개월수. '-' 는 수강이 없는 회원
  PERIODS = { '-' => nil, '1' => 0...3, '3' => 3...6, '6' => 6...12, '12' => 12...24, '24' => 24.. }.freeze

  def self.search(admin, params)
    filter(User.where(enable: true, branch_id: admin.branch_id, id: UserFc.where(admin_id: admin.id).select(:user_id)), params)
  end

  # 담당FC가 없는 회원. 직원의 로그인 계정은 뺀다.
  def self.unassigned(branch_id, params)
    filter(User.members.where(enable: true, branch_id: branch_id).where.missing(:user_fc), params)
  end

  def self.filter(scope, params)
    scope = by_status(scope, params[:status]) if STATUSES.include?(params[:status])
    scope = by_period(scope, params[:period]) if PERIODS.key?(params[:period])
    scope
  end
  private_class_method :filter

  # 회원마다 이용중, 예정, 지난 수강 순서로 하나씩. { user_id => enroll }
  def self.enrolls_for(users)
    list = enrolls.where(orders: { user_id: users.map(&:id) }).includes(order: :order_end).to_a
    list.group_by { |enroll| enroll.order.user_id }.transform_values do |own|
      own.max_by { |enroll| [%i[ended expired reserved using].index(enroll.status), enroll.id] }
    end
  end

  def self.by_status(scope, status)
    valid = own_enrolls.open_on(Date.current).arel.exists
    status == 'available' ? scope.where(valid) : scope.where.not(valid)
  end
  private_class_method :by_status

  def self.by_period(scope, period)
    return scope.where.not(own_enrolls.arel.exists) if period == '-'

    range = PERIODS[period]
    monthly = own_enrolls.where(period_type_id: 1)
    scope = scope.where((period == '1' ? own_enrolls : monthly.where(quantity: range.begin..)).arel.exists)
    range.end ? scope.where.not(monthly.where(quantity: range.end..).arel.exists) : scope
  end
  private_class_method :by_period

  def self.enrolls
    Enroll.joins(:order).where(enable: true, orders: { enable: true })
  end
  private_class_method :enrolls

  def self.own_enrolls
    enrolls.where('orders.user_id = users.id')
  end
  private_class_method :own_enrolls
end
