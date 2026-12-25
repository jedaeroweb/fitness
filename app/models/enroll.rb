class Enroll < ApplicationRecord
  include Sale

  # 횟수로 신청한 수강의 종료일 기본값(개월). 폼에서 고칠 수 있다.
  COUNT_MONTHS = 6

  has_one :enroll_trainer, dependent: :destroy
  has_many :reservations, dependent: :nullify

  scope :counted, -> { where(period_type_id: Course::COUNT) }
  # 그날 휴회 중인 수강을 뺀다.
  scope :not_stopped_on, ->(date) { where.not(order_id: UserStopOrder.where(user_stop_id: UserStop.on(date).select(:id)).select(:order_id)) }

  attribute :course_id, :integer
  attribute :trainer_id, :integer

  # 기간 단위는 과목을 따른다.
  before_validation -> { self.period_type_id = course.period_type_id if course }, if: :new_record?
  with_options on: :sale do
    validate :course_belongs_to_branch
    validate :quantity_fits_course, if: :new_record?
    validate -> { errors.add(:course_id, :unused) if course && !course.enable }, if: :new_record?
    validate :trainer_works_at_branch, if: :trainer_id
    validate :quantity_covers_reservations, if: -> { persisted? && counted? }
  end

  # 바뀐 수강 기간을 출입통제 서버에 맞춘다.
  after_save -> { AccessController.sync_later(order.user) }, if: -> { %w[start_datetime end_datetime enable order_id].any? { |name| saved_change_to_attribute?(name) } }
  after_destroy -> { AccessController.sync_later(order.user) }

  def self.for_branch(branch_id)
    joins(:order).where(enable: true, orders: { enable: true, branch_id: branch_id })
  end

  # 판매한 상품의 분류. nil 이면 분류가 없는 상품
  def self.in_category(category_id)
    where(order_id: OrderProduct.joins(:product).where(products: { product_category_id: category_id }).select(:order_id))
  end

  # { 분류 id => 수강 수 }
  def self.category_counts(enrolls)
    enrolls.joins(order: { order_products: :product }).group('products.product_category_id').distinct.count(:id)
  end

  def course
    persisted? ? sold_product&.course : Course.find_by(id: course_id)
  end

  def period_unit
    Course::PERIOD_UNITS.fetch(period_type_id, 'month')
  end

  def counted?
    period_type_id == Course::COUNT
  end

  # 아직 예약하지 않은 횟수. 끝난 예약과 기다리는 예약을 모두 뺀다.
  def remaining(except: nil)
    quantity - reservations.where(enable: true).where.not(id: except).count
  end

  # 한 번의 가격 x 강사 수수료율
  def session_commission(trainer)
    return unless trainer&.commission_rate.to_f.positive?

    (order.sell_price.fdiv(quantity) * trainer.commission_rate / 100).round
  end

  # 시작일부터 기간만큼 지난 종료일
  def period_end
    case period_unit
    when 'week' then start_date + quantity * 7 - 1
    when 'day' then start_date + quantity - 1
    when 'count' then start_date.months_since(COUNT_MONTHS) - 1
    else start_date.months_since(quantity) - 1
    end
  end

  def load_sale
    self.trainer_id = enroll_trainer&.admin_id
    super
  end

  def save_sale(branch_id)
    transaction { (super && save_trainer) || raise(ActiveRecord::Rollback) } || false
  end

  private

  # 횟수로 판 것은 남은 횟수로 센다.
  def refund_units
    counted? ? [quantity, remaining] : super
  end

  def sold_product
    persisted? ? order.order_products.first&.product : course&.product
  end

  # 과목 가격은 lesson_period 만큼의 값이라 그 배수로 계산한다.
  def full_price
    (sold_product.price * Rational(quantity, sold_product.course&.lesson_period || 1)).round
  end

  # 3개월짜리 과목은 3, 6, 9개월로만 신청할 수 있다.
  def quantity_fits_course
    return if course.nil? || quantity.nil? || (quantity % course.lesson_period).zero?

    errors.add(:quantity, :multiple, period: "#{course.lesson_period}#{I18n.t("enrolls.units.#{course.period_unit}")}")
  end

  def quantity_covers_reservations
    used = reservations.where(enable: true).count
    errors.add(:quantity, :less_than_used, count: used) if quantity && quantity < used
  end

  def save_trainer
    if trainer_id
      (enroll_trainer || build_enroll_trainer).update!(admin_id: trainer_id)
    else
      enroll_trainer&.destroy!
    end
    true
  end

  def course_belongs_to_branch
    errors.add(:course_id, :blank) if sold_product.nil? || sold_product.branch_id != order.branch_id
  end

  # 수정할 때 이미 맡고 있는 강사는 그만두었어도 그대로 둘 수 있다.
  def trainer_works_at_branch
    return if trainer_id == enroll_trainer&.admin_id

    errors.add(:trainer_id, :invalid) unless Admin.exists?(id: trainer_id, branch_id: order.branch_id, is_trainer: true, enable: true)
  end
end
