# 직원의 역할. 기본 역할 여섯 가지(company_id 가 없음)는 모든 회사가 같이 쓰고, 회사마다 역할을 더 만들 수 있다.
class Role < ApplicationRecord
  # 높은 등급부터. 회사가 만든 역할도 이 중 하나를 등급(role)으로 쓴다.
  RANKS = %w[super_administrator administrator sub_administrator operator sub_operator reader].freeze

  belongs_to :company, optional: true
  has_many :role_admins, dependent: :restrict_with_error
  has_many :admins, through: :role_admins
  has_many :permissions, as: :subject, dependent: :delete_all

  validates :title, presence: true, length: { maximum: 60 }
  validates :role, inclusion: { in: RANKS.drop(1) }, if: :custom?
  validate :title_unused, if: :custom?

  scope :available_to, ->(company_id) { where(enable: true, company_id: [nil, company_id]) }

  # 기본 역할
  def self.default(role)
    find_by(role: role, company_id: nil)
  end

  # 높은 등급부터, 같은 등급이면 기본 역할부터
  def self.ranked(company_id)
    available_to(company_id).sort_by { |role| [role.rank, role.custom? ? 1 : 0, role.id] }
  end

  # 자기 등급까지만 다른 직원에게 줄 수 있다.
  def self.assignable_by(admin)
    ranked(admin.branch.company_id).select { |role| role.rank >= admin.role.rank }
  end

  def rank
    RANKS.index(role) || RANKS.size
  end

  def custom?
    company_id.present?
  end

  def super?
    role == RANKS.first
  end

  # 쓰는 직원이 있으면 지우지 않는다. 삭제된 직원의 기록은 같은 등급의 기본 역할로 옮긴다.
  def remove
    return false if !custom? || admins.where(enable: true).exists?

    transaction do
      role_admins.update_all(role_id: Role.default(role).id)
      role_admins.reset
      destroy!
    end
    true
  end

  private

  def title_unused
    errors.add(:title, :taken) if Role.available_to(company_id).where.not(id: id).exists?(title: title.to_s.strip)
  end
end
