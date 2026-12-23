# 관리자로 로그인하는 테스트에서 쓰는 지점/관리자 생성
module AdminSetup
  PASSWORD = 'a12345'.freeze

  def create_branch(title)
    payment = Payment.find_or_create_by!(title: 'cash')
    Branch.create!(title: title, company: Company.create!(title: title), phone: '021234567',
                   branch_setting_attributes: { use_unique_number: true, branch_setting_payments_attributes: [{ payment_id: payment.id }] })
  end

  def create_admin(branch, email: 'admin@example.com', role: 'super_administrator')
    user = User.create!(branch: branch, name: 'admin', email: email, phone: email.first(20), password: PASSWORD)
    admin = Admin.create!(branch: branch, name: '상담사')
    RoleAdmin.create!(admin: admin, role: Role.find_or_create_by!(role: role) { |r| r.title = role })
    UserAdmin.create!(user: user, admin: admin)
    user
  end

  # seeds 와 같은 id 로 만든 정산 기본값
  def create_sales_masters
    Payment.find_or_create_by!(id: Payment::CASH) { |p| p.title = '현금결제' }
    Payment.find_or_create_by!(id: Payment::CARD) { |p| p.title = '카드결제' }
    AccountCategory.find_or_create_by!(id: Account::PURCHASE) { |c| c.title = '구입' }
    AccountCategory.find_or_create_by!(id: Account::REFUND) { |c| c.title = '환불' }
  end

  def create_locker(branch, title: '여자락커', price: 10_000, **attributes)
    Locker.create!(quantity: 5, product: Product.create!(branch: branch, title: title, price: price), **attributes)
  end
end
