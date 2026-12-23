class UserHeight < ApplicationRecord
  belongs_to :user

  validates :height, numericality: { greater_than: 10, less_than: 300 }
  validates_uniqueness_of :user_id
end
