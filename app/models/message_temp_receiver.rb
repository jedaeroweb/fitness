class MessageTempReceiver < ApplicationRecord
  belongs_to :message
  belongs_to :temp_user
end
