import { Controller } from "@hotwired/stimulus"

// 메시지 폼의 선택된 사용자 목록 (X 클릭 시 제거)
export default class extends Controller {
    connect() {
        if (!this.element.querySelector("[data-user-id]")) this.element.replaceChildren()
    }

    remove(event) {
        event.preventDefault()
        const item = event.target.closest("[data-user-id]")
        if (item) item.remove()
        // 줄바꿈만 남아 있으면 "선택한 회원이 없습니다" 안내(:empty)가 나오지 않는다.
        if (!this.element.querySelector("[data-user-id]")) this.element.replaceChildren()
    }
}
