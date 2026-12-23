# 고객지원 > 사용 설명서. 내용은 config/locales/support.*.yml 의 manual 에 있다.
class ManualsController < ApplicationController
  # 단계와 아이콘. 이 순서대로 나온다.
  STEPS = { signup: 'person_add', center: 'store', staff: 'badge', products: 'inventory_2', members: 'people', enrolls: 'receipt_long',
            lockers: 'lock', reservations: 'event', counsels: 'support_agent', messages: 'chat' }.freeze
  # 처음 온 사람이 먼저 할 일
  QUICK = %i[signup products members enrolls].freeze

  # GET /manual
  def show
  end
end
