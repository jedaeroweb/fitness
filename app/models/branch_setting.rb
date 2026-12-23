class BranchSetting < ApplicationRecord
  belongs_to :branch
  has_many :branch_setting_payments
  validates :branch_setting_payments, presence: true

  def payment_titles
    branch_setting_payments.where(enable: true).includes(:payment).order(:payment_id).map { |setting| setting.payment.title }
  end

  accepts_nested_attributes_for :branch_setting_payments, allow_destroy: true
end
