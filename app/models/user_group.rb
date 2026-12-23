class UserGroup < ApplicationRecord
  belongs_to :user
  belongs_to :group

  validate :same_branch

  private

  def same_branch
    errors.add(:group_id, :invalid) if group && user && group.branch_id != user.branch_id
  end
end
