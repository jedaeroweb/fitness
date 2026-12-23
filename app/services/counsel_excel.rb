# 상담 목록 엑셀 파일
class CounselExcel
  COLUMNS = %w[manager counselor user type question_course date result phone content].freeze

  def initialize(counsels)
    @counsels = counsels
  end

  def to_s
    package = Axlsx::Package.new
    package.workbook.add_worksheet(name: I18n.t(:counsel_list)) do |sheet|
      sheet.add_row(COLUMNS.map { |column| text("columns.#{column}") }, types: :string)
      # 내용이 "="로 시작해도 수식으로 실행되지 않게 한다.
      @counsels.each { |counsel| sheet.add_row(row(counsel), types: :string, escape_formulas: true) }
    end
    package.to_stream.read
  end

  private

  def row(counsel)
    [
      counsel.manager&.name || text(:not_inserted),
      counsel.admin&.name || text(:not_inserted),
      counsel.person&.name || text(:deleted_user),
      text("types.#{counsel.counsel_type}"),
      text("question_courses.#{counsel.question_course}"),
      counsel.registered_date.to_s,
      text(counsel.complete? ? :complete : :processing),
      ApplicationController.helpers.add_hyphen(counsel.person&.phone),
      counsel.counsel_content.content
    ].map(&:to_s)
  end

  def text(key)
    I18n.t(key, scope: :counsels)
  end
end
