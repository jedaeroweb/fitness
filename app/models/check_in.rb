class CheckIn < ApplicationRecord
  belongs_to :branch
  belongs_to :user

  validates_presence_of :branch_id, :user_id, :in_time
  validates_uniqueness_of :in_time, scope: :user_id, conditions: -> { where(enable: true) }, allow_nil: true
  validate :in_time_until_today

  def in_date(date)
    self.in_time = date
  end

  private

  def in_time_until_today
    errors.add(:in_time, :future) if in_time && in_time_changed? && in_time > Time.zone.now.end_of_day
  end
end
