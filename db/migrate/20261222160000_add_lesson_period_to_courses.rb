class AddLessonPeriodToCourses < ActiveRecord::Migration[8.1]
  def up
    # 과목 가격에 해당하는 기간. 예) 3개월: lesson_period 3, period_type_id 1(월)
    add_column :courses, :lesson_period, :integer, default: 1, null: false
    add_column :courses, :period_type_id, :integer, default: 1, null: false

    # 이름이 "3달", "6개월", "1년" 으로 끝나는 과목은 그 기간으로 채운다.
    select_rows('SELECT courses.id, products.title FROM courses INNER JOIN products ON products.id = courses.product_id').each do |id, title|
      number, unit = title.to_s.strip.match(/(\d{1,2})\s*(달|개월|년)\z/)&.captures
      months = number.to_i * (unit == '년' ? 12 : 1)
      execute("UPDATE courses SET lesson_period = #{months} WHERE id = #{id.to_i}") if months.between?(2, 200)
    end
  end

  def down
    remove_columns :courses, :lesson_period, :period_type_id
  end
end
