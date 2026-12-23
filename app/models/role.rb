class Role < ApplicationRecord
  validates_presence_of :title
  has_one :role_admin, dependent: :destroy
  has_one :admin, through: :role_admin, dependent: :destroy

  # 높은 권한부터
  RANKS = %w[super_administrator administrator sub_administrator operator sub_operator reader].freeze

  def rank
    RANKS.index(role) || RANKS.size
  end

  # 자기 권한까지만 다른 직원에게 줄 수 있다.
  def self.assignable_by(admin)
    where(enable: true).order(:id).select { |role| role.rank >= admin.role.rank }
  end
end
