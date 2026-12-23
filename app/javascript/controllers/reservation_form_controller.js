import { Controller } from "@hotwired/stimulus"

// 예약 폼: 왼쪽에서 고른 회원의 PT 수강을 불러오고, PT 가 아니면 수강 칸을 숨긴다.
export default class extends Controller {
    static targets = ["userId", "submit", "type", "manager", "enrollArea", "enrolls"]
    static values = { url: String }

    setUser(event) {
        if (event.target.id !== "sale_user" || !this.hasUserIdTarget) return
        const userId = event.target.querySelector("[data-user-id]")?.dataset.userId || ""
        this.userIdTarget.value = userId
        this.submitTarget.disabled = !userId
        const query = new URLSearchParams({ user_id: userId, manager_id: this.managerTarget.value })
        this.enrollsTarget.src = `${this.urlValue}?${query}`
    }

    // 숨긴 칸은 disabled 라서 보내지 않는다.
    changeType() {
        const pt = this.typeTarget.value === "PT"
        this.enrollAreaTarget.hidden = this.enrollAreaTarget.disabled = !pt
        if (pt) this.fillManager()
    }

    // 담당자를 아직 고르지 않았으면 수강의 담당강사로 채운다.
    fillManager() {
        const trainerId = this.enrollsTarget.querySelector("select")?.selectedOptions[0]?.dataset.trainerId
        if (!trainerId || this.managerTarget.value || !this.managerTarget.querySelector(`option[value="${trainerId}"]`)) return
        this.managerTarget.value = trainerId
    }
}
