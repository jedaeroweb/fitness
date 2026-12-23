# 신체정보 화면의 키, 몸무게 저장이 같이 쓰는 기능. 끝나면 언제나 신체정보 화면으로 돌아간다.
module Admin::BodyRecords
  extend ActiveSupport::Concern

  private

  def find_member(user_id)
    User.where(branch_id: session[:branch_id], enable: true).find(user_id)
  end

  def back_to_body(record, saved, message)
    flash_message = saved ? { notice: t(message) } : { alert: record.errors.full_messages.to_sentence }
    redirect_to admin_home_body_indexes_path(record.user_id), status: :see_other, **flash_message
  end
end
