class ProductCategory < ApplicationRecord
  validates_presence_of :title
  belongs_to :branch, counter_cache: true
  has_many :products, dependent: :destroy
  has_one :product_category_content, dependent: :destroy  
end
