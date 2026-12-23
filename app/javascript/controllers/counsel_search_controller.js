import { Controller } from "@hotwired/stimulus"

// 상담, 회원 검색 폼: 기본/항목별 탭, 접기/펴기(쿠키에 기억), 기간 버튼
export default class extends Controller {
    static targets = ["tab", "panel", "body", "icon", "manager", "managerField", "noManager", "startDate", "endDate"]
    static values = { cookie: { type: String, default: "counsel_search_open" } }

    show(event) {
        event.preventDefault()
        event.stopPropagation()
        this.open(event.currentTarget.dataset.type)
    }

    toggle() {
        if (this.bodyTarget.hidden) {
            this.open(this.panelTargets.find(panel => !panel.hidden).dataset.type)
        } else {
            this.bodyTarget.hidden = true
            this.iconTarget.textContent = "keyboard_arrow_down"
            this.tabTargets.forEach(tab => tab.classList.remove("active"))
            this.remember("closed")
        }
    }

    open(type) {
        this.bodyTarget.hidden = false
        this.iconTarget.textContent = "keyboard_arrow_up"
        this.panelTargets.forEach(panel => { panel.hidden = panel.dataset.type !== type })
        this.tabTargets.forEach(tab => tab.classList.toggle("active", tab.dataset.type === type))
        this.remember(type)
    }

    remember(state) {
        document.cookie = `${this.cookieValue}=${state};path=/admin;samesite=lax`
    }

    toggleManager() {
        this.managerFieldTarget.hidden = this.noManagerTarget.checked
        if (this.noManagerTarget.checked) this.managerTarget.value = ""
    }

    changePeriod(event) {
        const days = event.currentTarget.value
        const today = new Date()
        const start = new Date(today.getFullYear(), today.getMonth(), today.getDate() - Number(days))
        this.startDateTarget.value = days === "all" ? "" : this.format(start)
        this.endDateTarget.value = days === "all" ? "" : this.format(today)
    }

    format(date) {
        return [date.getFullYear(), date.getMonth() + 1, date.getDate()].map(n => String(n).padStart(2, "0")).join("-")
    }
}
