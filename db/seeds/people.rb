# 화면 테스트용 직원 30명과 회원 30명 (클럽미정 지점). 모두 지어낸 사람이고 사진은 그림이다.
# 이미 있는 사람은 건너뛰므로 여러 번 실행해도 된다. 이것만 넣을 때: bin/rails runner db/seeds/people.rb
# 문자가 실제로 나가지 않도록 전화번호는 배정되지 않은 010-0000 번호, 이메일은 example.com 을 쓴다.
require 'bcrypt'

branch = Branch.find(1)
picture = ->(name) { Rails.root.join('db/seeds/pictures', "#{name}.jpg").open }

# 이름, 남자, 생일, 전화번호, 입사일, 권한(role_id), FC, 강사, 수당(%)
admin_rows = [
  ['김도현', true, '1986-02-11', '010-0000-2001', '2019-03-04', 4, true, false, 0],
  ['이하은', false, '1992-06-23', '010-0000-2002', '2020-07-01', 5, true, false, 0],
  ['박준영', true, '1990-10-14', '010-0000-2003', '2021-01-11', 5, true, false, 0],
  ['최서윤', false, '1995-03-08', '010-0000-2004', '2022-05-16', 5, true, false, 0],
  ['정민재', true, '1988-12-01', '010-0000-2005', '2022-09-01', 5, true, false, 0],
  ['강예은', false, '1997-08-19', '010-0000-2006', '2023-04-10', 5, true, false, 0],
  ['조은우', true, '1999-05-27', '010-0000-2007', '2024-02-19', 5, true, false, 0],
  ['윤나래', false, '2000-11-11', '010-0000-2008', '2026-11-02', 6, true, false, 0],
  ['장태준', true, '1984-04-04', '010-0000-2009', '2018-06-01', 4, false, true, 45],
  ['임소희', false, '1991-09-30', '010-0000-2010', '2019-10-14', 5, false, true, 50],
  ['한승우', true, '1993-01-22', '010-0000-2011', '2020-03-02', 5, false, true, 30],
  ['오지민', false, '1996-07-07', '010-0000-2012', '2021-08-23', 5, false, true, 35],
  ['서강진', true, '1989-05-05', '010-0000-2013', '2021-12-01', 5, false, true, 40],
  ['신유나', false, '1998-02-17', '010-0000-2014', '2022-11-07', 5, false, true, 45],
  ['권혁진', true, '1982-10-26', '010-0000-2015', '2017-09-18', 4, false, true, 50],
  ['황지현', false, '1994-12-09', '010-0000-2016', '2023-07-03', 5, false, true, 30],
  ['안동현', true, '2001-03-31', '010-0000-2017', '2025-06-09', 5, false, true, 35],
  ['송가은', false, '1987-08-13', '010-0000-2018', '2024-10-21', 5, false, true, 40],
  ['류지훈', true, '1985-06-18', '010-0000-2019', '2018-01-15', 4, true, true, 45],
  ['홍세영', false, '1993-11-28', '010-0000-2020', '2020-12-07', 5, true, true, 50],
  ['남상철', true, '1975-01-09', '010-0000-2021', '2015-05-01', 2, false, false, 0],
  ['문정아', false, '1981-07-21', '010-0000-2022', '2016-08-16', 3, false, false, 0],
  ['배준호', true, '1990-04-12', '010-0000-2023', '2019-02-11', 3, false, false, 0],
  ['노현주', false, '1983-09-03', '010-0000-2024', '2020-04-20', 4, false, false, 0],
  ['고은별', false, '1999-10-17', '010-0000-2025', '2023-09-25', 5, false, false, 0],
  ['백승호', true, '1978-12-20', '010-0000-2026', '2021-03-15', 5, false, false, 0],
  ['전미숙', false, '1969-05-31', '010-0000-2027', '2022-01-24', 5, false, false, 0],
  ['선우진', true, '2003-08-24', '010-0000-2028', '2026-03-02', 6, false, false, 0],
  ['양다혜', false, '2004-06-10', nil, '2026-07-06', 6, false, false, 0],
  ['독고영재', true, '1971-02-02', '010-0000-2030', '2017-11-13', 5, false, false, 0],
]

# 이름, 남자, 생일, 전화번호, 이메일, 등록일, 그룹, 담당FC, 담당강사(위 직원의 순서), 직업, 방문경로, 회사, 메모
user_rows = [
  ['김민준', true, '1994-03-12', '010-0000-1001', 'member01@example.com', '2026-12-20', nil, 1, 9, 1, 1, '제대로웹', '무릎 부상 이력이 있어 하체 운동 주의'],
  ['이서연', false, '1998-07-25', '010-0000-1002', 'member02@example.com', '2026-12-18', 3, 1, nil, 2, 2, '한빛상사', nil],
  ['박도윤', true, '1987-11-02', '010-0000-1003', 'member03@example.com', '2026-12-10', 2, 2, 10, 3, 3, nil, nil],
  ['최지우', false, '2001-01-30', '010-0000-1004', 'member04@example.com', '2026-12-05', 1, 1, 11, 4, 4, nil, nil],
  ['정하준', true, '1979-05-17', '010-0000-1005', 'member05@example.com', '2026-11-28', 3, 3, nil, 5, 5, '푸른건설', '고혈압 약 복용중'],
  ['강수아', false, '1992-09-08', '010-0000-1006', 'member06@example.com', '2026-11-20', nil, 1, 12, nil, 6, nil, nil],
  ['조시우', true, '2006-04-21', '010-0000-1007', 'member07@example.com', '2026-11-11', 1, nil, nil, 7, 7, nil, nil],
  ['윤채원', false, '1985-12-24', '010-0000-1008', 'member08@example.com', '2026-10-30', 3, 1, nil, 8, 8, '서울디자인', '저녁 8시 이후에만 방문'],
  ['장건우', true, '1968-08-15', '010-0000-1009', nil, '2026-10-15', 2, 2, 13, 9, 1, nil, nil],
  ['임다은', false, '1996-02-29', '010-0000-1010', 'member10@example.com', '2026-10-01', 1, 1, nil, 10, 2, nil, nil],
  ['한지호', true, '1990-06-06', '010-0000-1011', 'member11@example.com', '2026-09-17', nil, 4, 14, 11, 3, '제대로웹', nil],
  ['오유진', false, '1974-10-10', '010-0000-1012', 'member12@example.com', '2026-09-02', 2, 1, nil, nil, 4, '한빛상사', nil],
  ['서현우', true, '2003-03-03', '010-0000-1013', 'member13@example.com', '2026-08-21', 1, 1, 15, 2, 5, nil, '대회 준비중. 식단 상담 원함'],
  ['신예린', false, '2008-05-05', '010-0000-1014', 'member14@example.com', '2026-08-08', 3, 2, nil, 3, 6, nil, nil],
  ['권태양', true, '1983-07-07', '010-0000-1015', 'member15@example.com', '2026-07-19', 2, nil, 9, 4, 7, '푸른건설', nil],
  ['황보라', false, '1989-01-01', '010-0000-1016', 'member16@example.com', '2026-07-01', nil, 1, nil, 5, 8, nil, nil],
  ['안재현', true, '1955-04-18', '010-0000-1017', nil, '2026-06-14', 3, 3, nil, 6, 1, nil, '허리 디스크 수술 이력'],
  ['송미경', false, '1961-11-23', '010-0000-1018', 'member18@example.com', '2026-05-30', 2, 1, 16, nil, 2, '서울디자인', nil],
  ['류승민', true, '1999-12-31', '010-0000-1019', 'member19@example.com', '2026-04-22', 1, 5, nil, 8, 3, nil, nil],
  ['홍길순', false, '1948-02-14', nil, nil, '2026-03-15', 3, nil, nil, 9, 4, nil, '보호자 연락처 확인 필요'],
  ['남궁민수', true, '1991-08-29', '010-0000-1021', 'member21@example.com', '2026-02-10', nil, 1, 17, 10, 5, '제대로웹', nil],
  ['김민준', true, '2000-10-05', '010-0000-1022', 'member22@example.com', '2026-01-05', 1, 2, nil, 11, 6, '한빛상사', nil],
  ['제갈은비', false, '1995-06-16', '010-0000-1023', 'member23@example.com', '2025-11-11', 3, 1, 18, 1, 7, nil, nil],
  ['문성호', true, '1972-03-27', '010-0000-1024', nil, '2025-08-30', 2, 4, nil, nil, 8, nil, nil],
  ['배소율', false, '2004-09-19', '010-0000-1025', 'member25@example.com', '2025-05-25', 1, nil, 20, 3, 1, '푸른건설', nil],
  ['마이클존슨', true, '1988-07-04', '010-0000-1026', 'member26@example.com', '2025-02-14', nil, 7, 9, 4, 2, nil, '영어로 안내'],
  ['응우옌티란', false, '1997-04-30', '010-0000-1027', 'member27@example.com', '2024-10-09', 2, 1, nil, 5, 3, nil, '한국어 안내 문자는 쉬운 말로'],
  ['노은', false, nil, nil, 'member28@example.com', '2024-06-01', 1, 3, 10, 6, 4, '서울디자인', nil],
  ['고영철', true, '1965-05-08', '010-0000-1029', 'member29@example.com', '2023-12-24', 3, 6, nil, 7, 5, nil, nil],
  ['백하늘', false, '2002-08-08', '010-0000-1030', 'member30@example.com', '2023-03-02', 2, 19, nil, nil, 6, nil, nil],
]

admins = admin_rows.each.with_index(1).map do |(name, gender, birthday, phone, registration_date, role_id, is_fc, is_trainer, commission_rate), no|
  Admin.find_by(branch: branch, name: name, phone: phone) || Admin.transaction do
    admin = Admin.create!(branch: branch, name: name, gender: gender, birthday: birthday, phone: phone, registration_date: registration_date,
                          is_fc: is_fc, is_trainer: is_trainer, commission_rate: commission_rate, role_admin_attributes: { role_id: role_id })
    picture.call(format('admin_%02d', no)).then { |file| AdminPicture.create!(admin: admin, picture: file) }
    admin
  end
end

# 비밀번호는 모두 a12345. 한 번만 암호화해서 같이 쓴다.
password_digest = BCrypt::Password.create('a12345')

user_rows.each.with_index(1) do |(name, gender, birthday, phone, email, registration_date, group_id, fc, trainer, job_id, visit_route_id, company, memo), no|
  next if User.exists?(branch: branch, name: name, phone: phone)

  User.transaction do
    user = User.create!(branch: branch, name: name, gender: gender, birthday: birthday, phone: phone, email: email, password_digest: password_digest,
                        registration_date: registration_date)
    UserUniqueNumber.create!(user: user, unique_number: format('S%04d', no))
    UserGroup.create!(user: user, group_id: group_id) if group_id
    UserFc.create!(user: user, admin: admins[fc - 1]) if fc
    UserTrainer.create!(user: user, admin: admins[trainer - 1]) if trainer
    UserAdditional.create!(user: user, job_id: job_id, visit_route_id: visit_route_id, company: company)
    UserContent.create!(user: user, content: memo) if memo
    UserPicture.create!(user: user, picture: picture.call(format('user_%02d', no)))
  end
end
