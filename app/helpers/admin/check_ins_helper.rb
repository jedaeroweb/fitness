module Admin::CheckInsHelper
  ENDING_SOON = 7

  # 목록에 쓰는 작은 얼굴 사진
  def member_thumb(user, size: 40)
    url = user&.user_picture ? "#{user.user_picture.picture.small_thumb.url}?v=#{user.user_picture.updated_at.to_i}" : '/images/no_photo.webp'
    image_tag url, alt: '', width: size, height: size, loading: 'lazy', class: 'rounded-circle object-fit-cover flex-shrink-0'
  end

  # 끝나는 날까지 남은 날. 일주일 이하면 눈에 띄게 보여준다.
  def days_left_badge(end_date)
    days = (end_date - Date.current).to_i
    return tag.span(t('check_ins.overdue', count: -days), class: 'badge text-bg-danger') if days.negative?

    text = days.zero? ? t('check_ins.ends_today') : t('check_ins.days_left', count: days)
    tag.span(text, class: "badge #{days <= ENDING_SOON ? 'text-bg-warning' : 'text-bg-secondary'}")
  end
end
