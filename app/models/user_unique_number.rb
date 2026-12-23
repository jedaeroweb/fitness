class UserUniqueNumber < ApplicationRecord
  belongs_to :user

  validates_presence_of :unique_number
  validates_length_of :unique_number, maximum: 60
end
