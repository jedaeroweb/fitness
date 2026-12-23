class LockerBreakdown < ApplicationRecord
  belongs_to :locker

  validates :no, uniqueness: { scope: :locker_id }
  validates :description, length: { maximum: 200 }
  validate { errors.add(:no, :invalid) if locker && !locker.numbers.cover?(no) }
end
