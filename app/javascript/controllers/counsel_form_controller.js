import { Controller } from "@hotwired/stimulus"

// 상담 폼: 왼쪽에서 회원을 고르거나 비회원 칸을 열어야 저장할 수 있다.
export default class extends Controller {
    static targets = ["userId", "submit", "visitor", "toggle", "icon", "fields"]
    // optional: 회원 정보가 이미 없어진 상담을 고칠 때
    static values = { optional: Boolean }

    // 왼쪽 회원 영역이 바뀔 때마다 고른 회원을 폼에 넣는다. 회원을 고르면 비회원 칸은 숨긴다.
    setUser(event) {
        if (event.target.id !== "sale_user") return
        const userId = event.target.querySelector("[data-user-id]")?.dataset.userId || ""
        this.userIdTarget.value = userId
        this.visitorTarget.hidden = Boolean(userId)
        this.showVisitor(!userId && !this.fieldsTarget.hidden)
    }

    toggleVisitor() {
        this.showVisitor(this.fieldsTarget.hidden)
        if (!this.fieldsTarget.hidden) this.fieldsTarget.querySelector("input")?.focus()
    }

    // 닫힌 칸은 disabled 라서 필수 검사도 하지 않고 보내지도 않는다.
    showVisitor(open) {
        this.fieldsTarget.hidden = this.fieldsTarget.disabled = !open
        this.toggleTarget.setAttribute("aria-expanded", open)
        this.iconTarget.textContent = open ? "keyboard_arrow_up" : "keyboard_arrow_down"
        this.submitTarget.disabled = !this.userIdTarget.value && !open && !this.optionalValue
    }
}
