class CompanyPicture < ApplicationRecord
  belongs_to :company
  validates :picture, presence: true
  mount_uploader :picture, CompanyPictureUploader
end
