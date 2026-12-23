class OrderContent < ApplicationRecord
  belongs_to :order

  validates_presence_of :content
end
