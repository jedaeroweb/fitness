class MessagePicture < ApplicationRecord
  belongs_to :message, inverse_of: :message_picture
  mount_uploader :picture, MessagePictureUploader
  validates_presence_of :picture
end
