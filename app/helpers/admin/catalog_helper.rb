# 과목, 락커, 운동복 화면
module Admin::CatalogHelper
  CATALOG_ICONS = { 'Course' => 'fitness_center', 'Locker' => 'lock', 'SportsWear' => 'checkroom', 'Product' => 'inventory_2' }.freeze

  def catalog_icon(model = model_class)
    CATALOG_ICONS.fetch(model.name)
  end

  # "과목 등록"
  def catalog_t(key, **options)
    t("catalog.#{key}", name: model_class.model_name.human, **options)
  end

  # 종류마다 다른 항목. [이름, 값] 의 목록이고 같은 종류면 항목 수도 같다.
  def catalog_facts(item)
    case item
    when Course then [[Course.human_attribute_name(:lesson_period), course_period(item)]]
    when Locker
      [[t('catalog.numbers'), t('catalog.number_range', from: item.numbers.first, to: item.numbers.last, count: item.quantity)],
       [t('catalog.renting'), locker_usage(item)]]
    when Product then [[t('catalog.kind'), item.sellable == item ? t('catalog.plain') : item.sellable.model_name.human]]
    when SportsWear then [[t('catalog.gender'), t(item.gender ? :male : :female)]]
    end
  end

  # 사용/미사용이 있는 화면인지. 전체 상품에는 과목과 락커가 섞여 있다.
  def enable_column?
    model_class != SportsWear
  end

  def switchable?(item)
    item.is_a?(Course) || item.is_a?(Locker)
  end

  # 끌어서 순서를 바꿀 수 있는지
  def sortable?
    can?(:edit, model_class) && @items.size > 1
  end

  def sort_item(item)
    { sort_list_target: 'item', id: item.id, move_url: polymorphic_path([:move, :admin, item]) } if sortable?
  end

  # 목록에서 고른 조건을 유지한 주소
  def catalog_url(target = model_class, action = nil, **changes)
    polymorphic_path([action, :admin, target].compact, catalog_params.merge(changes).compact_blank)
  end

  # 등록, 수정 화면의 오류. 상품의 오류는 "Product title" 대신 화면의 이름으로 보여준다.
  def catalog_errors(item)
    own = item.is_a?(Product) ? [] : item.errors.reject { |error| error.attribute.to_s.start_with?('product') }.map(&:full_message)
    own + item.product.errors.reject { |error| error.attribute.to_s.start_with?('product_') }.map(&:full_message)
  end

  private

  # "3 / 30" 과 고장 난 수
  def locker_usage(locker)
    @locker_renting ||= LockerRental.active.group(:locker_id).count
    @locker_broken ||= LockerBreakdown.group(:locker_id).count
    broken = @locker_broken[locker.id]
    usage = "#{@locker_renting[locker.id].to_i} / #{locker.quantity}"
    broken ? safe_join([usage, ' ', tag.span(t('catalog.broken', count: broken), class: 'badge text-bg-danger')]) : usage
  end
end
