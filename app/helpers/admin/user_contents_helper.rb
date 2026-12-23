module Admin::UserContentsHelper
  # 회원 메모, 주문 메모 탭
  def memo_tab_link(name, count, active)
    link_to admin_home_memos_path(@user, tab: (name if name != 'user')), class: ['nav-link', ('active' if active)] do
      safe_join([t("memos.tabs.#{name}"), ' ', tag.span(count, class: 'badge rounded-pill text-bg-secondary')])
    end
  end
end
