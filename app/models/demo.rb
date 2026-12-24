# 첫 화면의 "관리자 체험하기". 누구나 비밀번호 없이 들어오는 계정이므로 샘플 지점의 자료를 보기만 한다.
module Demo
  # 메일이 가지 않는 주소이고 비밀번호도 없어서, 체험 버튼으로만 로그인할 수 있다.
  EMAIL = 'demo@example.com'.freeze

  # 샘플 지점의 조회 전용 직원일 때만 쓴다. 없으면 첫 화면에 체험이 나오지 않는다.
  def self.user
    user = User.find_by(email: EMAIL, enable: true)
    user if user&.branch&.sample == 1 && user.admin&.working? && user.admin.branch_id == user.branch_id && user.admin.role?(:reader)
  end

  def self.create!
    return user if user

    branch = Branch.where(sample: 1, enable: true).order(:id).first!
    User.transaction do
      admin = Admin.create!(branch: branch, name: '체험용 계정', role_admin_attributes: { role_id: Role.default('reader').id })
      User.create!(branch: branch, name: '체험용 계정', email: EMAIL).tap { |user| UserAdmin.create!(user: user, admin: admin) }
    end
  end
end
