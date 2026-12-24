namespace :demo do
  desc '첫 화면의 "관리자 체험하기"에 쓸 조회 전용 계정을 샘플 지점에 만든다'
  task setup: :environment do
    user = Demo.create!
    puts "#{user.branch.title}: #{user.email}"
  end
end
