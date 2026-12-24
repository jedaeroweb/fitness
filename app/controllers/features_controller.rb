# 기능 소개. 제목은 첫 화면과 같고(front.features), 자세한 내용은 config/locales/intro.*.yml 의 features_page 에 있다.
class FeaturesController < ApplicationController
  # 기능과 아이콘. 첫 화면도 이 순서대로 나온다.
  FEATURES = { members: 'people', sales: 'receipt_long', lockers: 'lock', reservations: 'event', counsels: 'support_agent', messages: 'chat' }.freeze
  EXTRAS = { staff: 'badge', products: 'inventory_2', devices: 'devices' }.freeze

  # GET /features
  def index
  end
end
