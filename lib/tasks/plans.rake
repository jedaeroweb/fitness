namespace :plans do
  desc '유료 상품을 신청하고 기다리는 회사 목록'
  task requests: :environment do
    companies = Company.where.not(requested_service_level_id: nil).includes(:requested_service_level, branches: { admins: :user }).order(:id)
    puts '기다리는 신청이 없습니다.' if companies.empty?
    companies.each do |company|
      emails = company.branches.flat_map(&:admins).filter_map { |admin| admin.user&.email }.first(3)
      puts [company.id, company.title, company.requested_service_level.title, company.created_at.to_date, emails.join(', ')].join("\t")
    end
  end

  desc '신청한 상품을 적용한다: bin/rails "plans:approve[회사번호]"'
  task :approve, [:company_id] => :environment do |_, args|
    company = Company.find(args.fetch(:company_id))
    abort '신청한 상품이 없습니다.' unless company.approve_requested_plan
    puts "#{company.title}: #{company.service_level.title} 적용"
  end
end
