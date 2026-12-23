class Group < ApplicationRecord
  validates_presence_of :title
  validates_uniqueness_of :title, scope: :branch_id
  belongs_to :branch
  has_many :user_groups, dependent: :delete_all
  has_many :users, through: :user_groups, autosave: true

  # 회원은 그룹 하나에만 들어가므로, 다른 그룹에 있던 회원은 거기서 빠진다. 넣은 사람 수를 돌려준다.
  def add_users(users)
    transaction do
      ids = users.where.not(id: user_groups.select(:user_id)).ids
      UserGroup.where(user_id: ids).delete_all
      UserGroup.insert_all!(ids.map { |id| { user_id: id, group_id: self.id } }) if ids.any?
      ids.size
    end
  end

  def remove_users(users)
    user_groups.where(user_id: users.ids).delete_all
  end
end
