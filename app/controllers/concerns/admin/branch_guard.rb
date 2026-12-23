# 다른 지점의 자료를 번호만 바꿔서 열거나 고치지 못하게 한다. 관리자 화면 모두에 적용된다.
module Admin::BranchGuard
  extend ActiveSupport::Concern

  GUARDED_IDS = { user_id: 'User', admin_id: 'Admin', order_id: 'Order', product_id: 'Product', product_category_id: 'ProductCategory' }.freeze
  # branch_id 가 없는 자료는 이 관계를 따라가서 지점을 찾는다.
  OWNERS = %i[user admin order product message prepared_message counsel].freeze

  class_methods do
    # 요청에 이 이름으로 들어온 번호가 다른 지점의 것이면 404. 모델이나 컨트롤러가 직접 확인하지 않는 화면에서 쓴다.
    def guard_params(*names)
      before_action -> { guard_ids(params.to_unsafe_h, GUARDED_IDS.slice(*names).stringify_keys) }
    end
  end

  private

  def guard_branch
    record = instance_variable_get("@#{controller_name.singularize}")
    raise ActiveRecord::RecordNotFound if record.is_a?(ApplicationRecord) && record.persisted? && foreign?(record)
  end

  def guard_ids(value, models)
    case value
    when Hash
      value.each do |key, item|
        model = models[key.to_s]
        next guard_ids(item, models) if model.nil? || item.is_a?(Hash)

        raise ActiveRecord::RecordNotFound if model.constantize.where(id: item).any? { |record| foreign?(record) }
      end
    when Array then value.each { |item| guard_ids(item, models) }
    end
  end

  def foreign?(record)
    branch_id = branch_id_of(record)
    branch_id.present? && branch_id != @current_branch.id
  end

  def branch_id_of(record)
    return record.branch_id if record.has_attribute?(:branch_id)

    owner = OWNERS.find { |name| record.class.reflect_on_association(name) }
    record.public_send(owner)&.branch_id if owner
  end
end
