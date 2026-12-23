class ServiceLevel < ApplicationRecord
  # 최고관리자가 지점을 옮겨 다닐 수 있는 등급: special, premium
  BRANCH_SWITCH_IDS = [2, 3].freeze

  # 무료. 그룹을 쓸 수 없다.
  FREE_ID = 1

  PLANS = { 1 => 'free', 2 => 'special', 3 => 'premium' }.freeze

  validates_presence_of :title
  has_many :companies

  def plan
    PLANS[id]
  end

  # 무료에는 아이콘이 없다.
  def icon
    "/images/plans/#{plan}.svg" if %w[special premium].include?(plan)
  end
end
