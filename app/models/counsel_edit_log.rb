class CounselEditLog < ApplicationRecord
  SEARCH_PARAMS = %i[start_date end_date date_p user_id counsel_id].freeze

  belongs_to :counsel
  # 수정자
  belongs_to :admin, optional: true
  has_many :counsel_edit_log_fields, dependent: :destroy

  # 상담 하나의 이력을 볼 때는 기간을 따지지 않는다.
  def self.search(params)
    scope = all
    scope = scope.where(counsels: { user_id: params[:user_id] }) if params[:user_id].present?
    return scope.where(counsel_id: params[:counsel_id]) if params[:counsel_id].present?

    from, to = Counsel.parse_date(params[:start_date]), Counsel.parse_date(params[:end_date])
    scope = scope.where(created_at: from.beginning_of_day..) if from
    scope = scope.where(created_at: ..to.end_of_day) if to
    scope
  end
end
