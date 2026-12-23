# 판매 폼(락커 대여, 수강)과 상담 폼 왼쪽의 회원 검색과 사용자정보
module Admin::MemberPicker
  extend ActiveSupport::Concern

  included do
    helper_method :sale_user
  end

  private

  def branch_users
    User.where(branch_id: session[:branch_id], enable: true)
  end

  def set_members(page = params[:page])
    @members = branch_users.order(id: :desc).page(page).per(10)
    word = params[:search_word].to_s.strip
    return if word.empty?

    field = params[:search_field] == 'phone' ? 'phone' : 'name'
    # 전화번호는 010-1234 처럼 입력해도 찾는다.
    word = word.delete('^0-9').presence || word if field == 'phone'
    @members = @members.where("#{field} LIKE ? ESCAPE '!'", "%#{User.sanitize_sql_like(word, '!')}%")
  end

  # 새로 팔 때는 이 지점 회원만 고를 수 있다.
  def sale_user(sale)
    sale.new_record? ? branch_users.find_by(id: sale.user_id) : sale.user
  end
end
