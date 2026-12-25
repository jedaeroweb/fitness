# 지점의 출입통제(IST) MSSQL 서버. 회원의 수강 기간에 맞춰 카드를 쓸 수 있게 하거나 막는다.
# 접속 정보는 운영자가 rake access_control:add 로 등록한다. 아무 주소로나 접속할 수 있게 되므로 센터가 고치는 화면은 두지 않는다.
class AccessController < ApplicationRecord
  # IST 가 받는 카드번호. 회원번호(user_unique_numbers)에 적는다.
  CARD_NO = /\A\d{10}\z/

  belongs_to :branch
  has_many :devices, -> { where(enable: true) }, class_name: 'AccessControllerDevice', dependent: :destroy

  encrypts :password

  validates :host, :database, :username, :password, presence: true
  validates :port, numericality: { only_integer: true, in: 1..65_535 }

  scope :active, -> { joins(:branch).where(enable: true, branches: { enable: true }) }

  # 회원이 바뀌었을 때 그 지점의 서버마다 따로 맞춘다. 한 서버가 꺼져 있어도 다른 서버는 맞춰진다.
  def self.sync_later(user, branch_ids: [user&.branch_id])
    return if user.nil?

    active.where(branch_id: branch_ids.compact.uniq).find_each { |controller| AccessControlJob.perform_later(controller, user) }
  end

  # 이 지점의 서버에 접속한다. 블록은 IstUser 를 받는다.
  def connect
    MssqlClient.open(host: host, port: port, database: database, username: username, password: password) do |db|
      yield IstUser.new(db, devices: devices.to_a, access_right: access_right)
    end
  end

  def sync(user)
    record_result { connect { |ist| sync_user(ist, user) } }
  end

  # 카드가 있는 회원 모두. 오늘 시작하는 수강과, 서버가 꺼져 있어 놓친 변경을 맞춘다. 맞춘 회원 수를 돌려준다.
  def sync_all
    record_result do
      connect do |ist|
        User.where(branch_id: branch_id).joins(:user_unique_number).preload(:user_unique_number).find_each.count { |user| sync_user(ist, user, skip_ended: true) }
      end
    end
  end

  private

  # skip_ended: 이미 막혀 있거나 등록된 적이 없는 회원은 넘어간다.
  def sync_user(ist, user, skip_ended: false)
    card_no = user.user_unique_number&.unique_number.to_s.strip
    enroll = current_enroll(user) if card_no.match?(CARD_NO)
    data = { user_id: user.id, user_name: user.name, card_no: card_no, transaction_date: user.registration_date }
    if enroll
      # 삭제한 회원의 번호를 다시 쓰면 한 카드에 두 사람이 등록되므로 전 사람은 지운다.
      deleted_owners(card_no).each { |id| ist.delete(id) }
      return ist.insert(data.merge(start_date: enroll.start_date, end_date: enroll.end_date))
    end
    return false if !user.enable? && UserUniqueNumber.used_in(branch_id).exists?(unique_number: card_no)

    registered = ist.content(user.id)
    return false if skip_ended && (registered.nil? || registered['IDValidDateEnd'].to_s < Date.current.strftime('%Y%m%d'))

    # 회원번호를 지웠거나 카드번호가 아닌 것으로 바꿨으면 등록되어 있던 카드를 막는다.
    data[:card_no] = registered&.fetch('IDRF').to_s unless card_no.match?(CARD_NO)
    return false unless data[:card_no].match?(CARD_NO)

    ist.stop(data)
  end

  def deleted_owners(card_no)
    UserUniqueNumber.joins(:user).where(unique_number: card_no, users: { branch_id: branch_id, enable: false }).pluck(:user_id)
  end

  # 오늘 쓸 수 있는 기간제 수강 중 가장 늦게 끝나는 것. PT 같은 횟수제는 출입과 상관없고, 휴회 중인 수강으로는 들어올 수 없다.
  def current_enroll(user)
    return unless user.enable? && user.branch_id == branch_id

    today = Date.current
    Enroll.for_branch(branch_id).where(orders: { user_id: user.id }).where.not(period_type_id: Course::COUNT)
          .where(start_datetime: ..Time.current).open_on(today).not_stopped_on(today).order(end_datetime: :desc).first
  end

  def record_result
    result = yield
    update_columns(last_synced_at: Time.current, last_error: nil)
    result
  rescue MssqlClient::Error => e
    update_columns(last_error: e.message.first(255))
    raise
  end
end
