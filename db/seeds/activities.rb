# people.rb 의 회원들에게 넣는 화면 테스트용 수강, 락커 대여, 상담, 출입 기록 (클럽미정 지점)
# 날짜는 실행한 날을 기준으로 만든다. 이미 기록이 있는 회원은 건너뛰므로 여러 번 실행해도 된다.
# 이것만 넣을 때: bin/rails runner db/seeds/activities.rb
branch = Branch.find(1)
today = Date.current
# 회원번호 S0001 => 1
members = User.where(branch: branch).joins(:user_unique_number).includes(:user_unique_number, :user_trainer)
              .where("user_unique_numbers.unique_number LIKE 'S____'").index_by { |user| user.user_unique_number.unique_number.delete('S').to_i }

save = lambda do |sale|
  sale.save_sale(branch.id) || raise("#{sale.class}(#{sale.user&.name}): #{sale.errors.full_messages.join(', ')}")
  sale
end

# 회원 => [과목, 개월수, 며칠 전 시작(음수는 예정), 결제방법, 할인(%)]
# 과목 1: 1달, 2: 3달, 3: 6달, 4: 1년, 5: PT. 14, 25, 30번은 만료가 가깝고 20, 27, 28번은 수강이 없다.
enroll_rows = {
  1 => [[1, 1, 2, 'card', 0]], 2 => [[2, 3, 4, 'cash', 10]], 3 => [[3, 6, 12, 'card', 0]], 4 => [[4, 12, 17, 'mix', 20]], 5 => [[2, 3, 24, 'cash', 0]],
  6 => [[1, 1, 45, 'card', 0]], 7 => [[1, 1, 41, 'card', 0], [1, 1, 10, 'card', 0]], 8 => [[3, 6, 53, 'mix', 5]], 9 => [[4, 12, 68, 'cash', 10]],
  10 => [[1, 1, 82, 'card', 0]], 11 => [[2, 3, 96, 'card', 0]], 12 => [[4, 24, 111, 'card', 30]], 13 => [[2, 3, 123, 'card', 0], [5, 1, 5, 'cash', 0]],
  14 => [[2, 3, 86, 'card', 0]], 15 => [[2, 3, 157, 'card', 0], [3, 6, 60, 'card', 10]], 16 => [[1, 1, -5, 'card', 0]], 17 => [[3, 6, 190, 'cash', 50]],
  18 => [[4, 12, 205, 'card', 0]], 19 => [[1, 1, 240, 'card', 0]], 21 => [[3, 6, 310, 'card', 0], [2, 3, 20, 'mix', 0]], 22 => [[4, 12, 350, 'cash', 15]],
  23 => [[4, 12, 405, 'card', 0], [4, 12, -3, 'card', 10]], 24 => [[2, 3, 470, 'card', 0]], 25 => [[1, 1, 27, 'card', 0]], 26 => [[4, 24, 500, 'card', 25]],
  29 => [[3, 6, 900, 'cash', 0], [3, 6, 700, 'cash', 0], [4, 12, 300, 'card', 10]], 30 => [[2, 3, 88, 'card', 0]]
}

# 회원 => [개월수, 며칠 전 시작, 번호(nil 은 미정), 종료 처리]
rental_rows = {
  1 => [1, 2, 5], 2 => [3, 4, 3], 4 => [6, 17, 7], 5 => [1, 40, 12], 8 => [3, 53, 10], 9 => [12, 68, 1], 12 => [3, 100, 15], 13 => [1, -3, 8],
  15 => [3, 60, 2], 18 => [1, 200, 20, :ended], 21 => [3, 20, 9, :refunded], 22 => [12, 350, 21], 23 => [1, 3, nil], 26 => [6, 30, 22], 30 => [1, 25, 4]
}

lockers = { true => '남자락커', false => '여자락커' }.to_h do |male, title|
  product = Product.find_by(branch: branch, title: title) || Product.create!(branch: branch, product_category_id: 3, title: title, price: 10_000)
  locker = Locker.find_by(product: product) || Locker.create!(product: product, quantity: 30, gender: male, use_not_set: true).tap do |created|
    created.locker_breakdowns.create!(no: male ? 13 : 6, description: male ? '잠금장치 고장' : '문짝 파손')
  end
  [male, locker]
end

members.each do |no, user|
  next if user.orders.exists?

  User.transaction do
    enroll_rows.fetch(no, []).each do |course_id, months, days_ago, payment_method, discount|
      course = Course.find(course_id)
      price = course.product.price * months / course.lesson_period * (100 - discount) / 100
      start = today - days_ago
      enroll = Enroll.new(user_id: user.id, course_id: course.id, trainer_id: user.user_trainer&.admin_id, quantity: months, period_type_id: 1, start_date: start,
                          price: price, payment_method: payment_method, mix_cash: price / 2, mix_card: price - price / 2, transaction_date: [start, today].min)
      enroll.end_date = enroll.period_end
      save.call(enroll)
    end

    months, days_ago, locker_no, finish = rental_rows[no]
    next unless months

    start = today - days_ago
    rental = save.call(LockerRental.new(user_id: user.id, locker: lockers[user.gender], no: locker_no, quantity: months, start_date: start, end_date: start.months_since(months) - 1,
                                        price: 10_000 * months, transaction_date: [start, today].min))
    refund = { Payment::CASH => rental.calculated_refund } if finish == :refunded
    raise "LockerRental(#{user.name}): #{rental.errors.full_messages}" if finish && !rental.finish(end_on: rental.last_end_on, refund: refund)
  end
end

# 최근 60일 중 수강 기간에만, 회원마다 일주일에 1~5번 정해진 시간대에 온다.
members.each do |no, user|
  next if CheckIn.exists?(user: user)

  random = Random.new(no)
  periods = Enroll.joins(:order).where(orders: { user_id: user.id }).map { |enroll| enroll.start_date..enroll.end_date }
  per_week, hour = random.rand(1..5), random.rand(6..21)
  CheckIn.transaction do
    (today - 60..today).each do |date|
      next unless periods.any? { |period| period.cover?(date) } && random.rand(7) < per_week

      time = date.in_time_zone.change(hour: hour, min: random.rand(60))
      CheckIn.create!(branch: branch, user: user, in_time: time) if time <= Time.current
    end
  end
end

# 상담회원(회원번호 또는 방문자 이름), 구분, 문의유형, 처리완료, 며칠 전, 담당FC, 상담자, 내용
counsel_rows = [
  [1, 'E', 'default', true, 3, '김도현', '문정아', '한 달만 먼저 다녀보고 싶다고 하여 1달권 안내함.'],
  [2, 'A', 'default', true, 6, '김도현', '김도현', '평일 저녁 혼잡도 문의. 3달 등록 시 할인 안내함.'],
  [6, 'A', 'default', false, 4, '김도현', '이하은', '회원권이 끝나 재등록 여부 확인 필요. 다시 전화하기로 함.'],
  [10, 'A', 'default', false, 9, '김도현', '김도현', '재등록 안내 문자 요청.'],
  [13, 'E', 'pt', true, 7, '김도현', '장태준', '대회 준비로 PT 상담. 주 2회 희망.'],
  [16, 'E', 'default', true, 1, '김도현', '문정아', '다음 주부터 시작하기로 하고 등록함.'],
  [3, 'E', 'pt', false, 11, '이하은', '박준영', '자세 교정 PT 가격 문의.'],
  [5, 'A', 'default', true, 26, '박준영', '박준영', '혈압약 복용 중. 유산소 위주로 안내함.'],
  [17, 'E', 'default', false, 15, '박준영', '문정아', '허리 수술 후 가능한 운동 문의.'],
  [20, 'A', 'default', false, 30, nil, '노현주', '보호자가 대신 문의함. 시니어 할인 여부 확인 필요.'],
  [27, 'E', 'default', false, 2, '김도현', '문정아', '통역이 가능한 직원 요청.'],
  [28, 'A', 'pt', false, 45, nil, '고은별', 'PT 체험 수업 문의.'],
  ['강민서', 'A', 'default', false, 0, '김도현', '김도현', '가격과 운영시간 문의. 이번 주 방문 예정.'],
  ['오세훈', 'E', 'default', false, 1, '김도현', '문정아', '시설 둘러봄. 회사 동료 3명과 함께 등록 검토.'],
  ['윤지아', 'E', 'pt', false, 5, '김도현', '임소희', '산후 다이어트 PT 상담.'],
  ['조현준', 'A', 'default', true, 13, '김도현', '김도현', '거리가 멀어 등록하지 않기로 함.'],
  ['Emily Clark', 'E', 'pt', false, 8, '이하은', '이하은', '영어 가능한 강사 문의.'],
  ['한소라', 'A', 'default', false, 17, '이하은', '노현주', '주차 가능 여부 문의.'],
  ['최동욱', 'E', 'default', true, 21, '최서윤', '최서윤', '6달권 가격 비교 후 다시 방문하기로 함.'],
  ['임나연', 'A', 'pt', false, 28, '정민재', '정민재', '무릎 재활 운동 가능 여부 문의.'],
  ['송태호', 'E', 'default', false, 38, nil, '배준호', '락커와 운동복 대여 가격 문의.'],
  ['유가을', 'A', 'default', false, 52, nil, '배준호', '여성 전용 공간이 있는지 문의.'],
  ['백준서', 'E', 'pt', true, 75, '강예은', '한승우', '체험 수업 후 다른 곳에 등록함.'],
  ['문하린', 'A', 'default', false, 120, '윤나래', '고은별', '학생 할인 문의.']
]

admins = Admin.where(branch: branch).order(:id).index_by(&:name)
counsel_rows.each.with_index(1) do |(person, type, course, complete, days_ago, manager, counselor, content), no|
  phone = format('010-0000-%04d', 3000 + no)
  attributes = person.is_a?(Integer) ? { user: members[person] } : { user_name: person, user_phone: phone }
  next if attributes.key?(:user) && (members[person].nil? || Counsel.exists?(user: members[person]))
  next if TempUser.exists?(branch: branch, phone: phone.delete('-'))

  Counsel.create!(branch: branch, counsel_type: type, question_course: course, complete: complete, registered_date: today - days_ago, manager: admins[manager],
                  admin: admins[counselor], counsel_content_attributes: { content: content }, **attributes)
end

# 횟수로 쓰는 PT 과목과 예약. 예약이 하나라도 있으면 넣지 않는다.
unless Reservation.exists?(branch: branch)
  pt = Product.find_by(branch: branch, title: 'PT 10회')&.course ||
       Course.create!(product: Product.create!(branch: branch, product_category: Course.find(5).product.product_category, title: 'PT 10회', price: 500_000), lesson_period: 10, period_type_id: Course::COUNT, order_no: 6)
  trainers = Admin.where(branch: branch, is_trainer: true, enable: true).order(:id).first(5)
  contents = ['스쿼트 자세 확인', '하체 위주', '어깨 통증 있음', nil, nil]

  # [회원, 신청 횟수, 며칠 전 신청, 일주일에 몇 번, 시작 시간]
  [[2, 10, 14, 1, 19], [5, 20, 20, 2, 10], [8, 10, 10, 2, 18], [12, 30, 25, 2, 20], [13, 10, 7, 1, 11], [15, 20, 16, 2, 19], [22, 10, 3, 1, 14], [30, 10, 21, 2, 17]].each_with_index do |(no, count, days_ago, per_week, hour), index|
    next unless (user = members[no])

    Reservation.transaction do
      trainer, start = trainers[index % trainers.size], today - days_ago
      enroll = Enroll.new(user_id: user.id, course_id: pt.id, trainer_id: trainer.id, quantity: count, period_type_id: Course::COUNT, start_date: start,
                          price: 50_000 * count, payment_method: 'card', transaction_date: start)
      enroll.end_date = enroll.period_end
      save.call(enroll)

      dates = (start..today + 10).select { |date| (date.wday - index) % 7 == 1 || (per_week == 2 && (date.wday - index) % 7 == 4) }.first(count)
      dates.each_with_index do |date, turn|
        reservation = Reservation.new(branch: branch, user: user, manager: trainer, enroll: enroll, date: date, time: format('%02d:00', hour), content: contents[turn % 5])
        reservation.save_reservation || raise("Reservation(#{user.name}): #{reservation.errors.full_messages.join(', ')}")
        reservation.finish(turn == 2 ? 'no_show' : 'complete') if date < today
      end
    end
  end

  [[27, 'Counsel', 1, 15], [16, 'OT', 2, 16], [20, 'Etc', 0, 13]].each do |no, type, days, hour|
    Reservation.new(branch: branch, user: members[no], manager: trainers.first, reservation_type: type, date: today + days, time: "#{hour}:00", progress_time: 30).save_reservation if members[no]
  end
end
