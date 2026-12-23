# 몸무게 한 번의 기록. created_at 이 측정일이다.
class UserWeight < ApplicationRecord
  belongs_to :user

  # 폼에서 고른 측정일
  attribute :measured_on, :date

  validates :weight, numericality: { greater_than: 10, less_than: 300 }
  with_options on: :measure do
    validates :measured_on, presence: true
    validate :measured_on_not_future
  end

  before_create :apply_measured_on, if: :measured_on

  # 그래프에 쓸 [측정일, 몸무게]. 같은 날 여러 번 쟀으면 평균을 낸다.
  def self.daily_averages
    order(:created_at, :id).pluck(:created_at, :weight).group_by { |time, _| time.to_date }
                           .map { |date, rows| [date.iso8601, (rows.sum(&:last) / rows.size).round(1)] }
  end

  private

  # 오늘이면 지금 시각, 지난 날이면 그날 낮 12시
  def apply_measured_on
    self.created_at = measured_on == Date.current ? Time.current : measured_on.in_time_zone + 12.hours
  end

  def measured_on_not_future
    errors.add(:measured_on, :future) if measured_on && measured_on > Date.current
  end
end
