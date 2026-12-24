# 예약. PT 는 횟수로 신청한 수강에서 한 번씩 쓴다.
class Reservation < ApplicationRecord
  TYPES = %w[PT FPT OT Counsel Etc].freeze
  # 강사가 있어야 하는 예약
  LESSON_TYPES = %w[PT FPT].freeze
  # 회원에게 "수업"이라고 알리는 예약
  SESSION_TYPES = %w[PT FPT OT].freeze
  STATUSES = %w[waiting complete no_show].freeze
  HOURS = (5..23)
  PROGRESS_TIMES = (10..60).step(10).to_a.freeze

  belongs_to :branch
  belongs_to :user
  belongs_to :manager, class_name: 'Admin', optional: true
  belongs_to :enroll, optional: true

  # 폼에서는 시작시간을 날짜와 시간(HH:MM)으로 나누어 받는다.
  attribute :date, :date
  attribute :time, :string
  # 기간제 수강이 남은 회원만 PT 를 예약할 수 있는지
  attr_accessor :period_enroll_required

  normalizes :content, with: ->(content) { content.strip.presence }
  after_initialize :split_start_time
  before_validation :join_start_time
  before_validation -> { self.enroll = nil }, unless: :pt?

  validates :reservation_type, inclusion: { in: TYPES }
  validates :status, inclusion: { in: STATUSES }
  validates :progress_time, inclusion: { in: PROGRESS_TIMES }
  validates :start_time, presence: true
  validates :manager_id, presence: true, if: -> { reservation_type.in?(LESSON_TYPES) }
  validate :user_belongs_to_branch, if: :user_id_changed?
  validate :manager_works_at_branch, if: -> { manager_id && (manager_id_changed? || reservation_type_changed?) }
  validate :enroll_is_usable, if: -> { pt? && user && (new_record? || enroll_id_changed? || reservation_type_changed?) }
  validate :period_enroll_covers_date, if: -> { pt? && period_enroll_required && user && start_time && start_time_changed? }

  scope :for_branch, ->(branch_id) { where(branch_id: branch_id, enable: true) }
  scope :on_dates, ->(dates) { where(start_time: dates.first.beginning_of_day..dates.last.end_of_day) }

  STATUSES.each { |name| define_method(:"#{name}?") { status == name } }

  def pt?
    reservation_type == 'PT'
  end

  # 폼에서 받은 날짜와 시간이 저장된 시작시간과 다른지
  def changed_time?
    join_start_time
    start_time_changed?
  end

  # 남은 횟수를 확인하는 동안 같은 수강을 다른 예약이 쓰지 못하게 한다.
  def save_reservation
    transaction do
      Enroll.lock.find_by(id: enroll_id) if enroll_id
      save
    end
  end

  # 미출석도 횟수는 쓴 것으로 본다. 수수료는 완료한 수업에만 붙는다.
  def finish(status)
    self.status = status
    self.completed_at = waiting? ? nil : Time.current
    self.commission = complete? ? calculated_commission : nil
    save(validate: false)
  end

  # 같은 담당자의 시간이 겹치는 다른 예약
  def overlapping
    return Reservation.none unless manager_id

    Reservation.for_branch(branch_id).where(manager_id: manager_id).where.not(id: id).where('start_time < ? AND end_time > ?', end_time, start_time)
  end

  private

  # 한 번의 가격 x 강사 수수료율
  def calculated_commission
    enroll&.session_commission(manager)
  end

  def split_start_time
    return unless has_attribute?(:start_time) && start_time && date.nil?

    self.date = start_time.to_date
    self.time = start_time.strftime('%H:%M')
  end

  def join_start_time
    self.start_time = date && time.to_s.match?(/\A([01]\d|2[0-3]):[0-5]\d\z/) ? Time.zone.parse("#{date} #{time}") : nil
    self.end_time = start_time + progress_time.minutes if start_time && progress_time
  end

  def user_belongs_to_branch
    errors.add(:user_id, :blank) unless User.exists?(id: user_id, branch_id: branch_id, enable: true)
  end

  def manager_works_at_branch
    staff = Admin.where(id: manager_id, branch_id: branch_id, enable: true)
    staff = staff.where(is_trainer: true) if reservation_type.in?(LESSON_TYPES)
    errors.add(:manager_id, reservation_type.in?(LESSON_TYPES) ? :not_trainer : :invalid) unless staff.exists?
  end

  def enroll_is_usable
    owned = Enroll.for_branch(branch_id).counted.not_ended.find_by(id: enroll_id, orders: { user_id: user_id })
    return errors.add(:enroll_id, :blank) unless owned

    errors.add(:enroll_id, :used_up) unless owned.remaining(except: id).positive?
  end

  def period_enroll_covers_date
    covered = Enroll.for_branch(branch_id).where(orders: { user_id: user_id }).where.not(period_type_id: Course::COUNT).open_on(start_time.to_date).exists?
    errors.add(:base, :no_period_enroll, name: user.name) unless covered
  end
end
