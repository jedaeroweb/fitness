import { Controller } from "@hotwired/stimulus"

// 락커 대여 등록/수정/이동 폼: 기간과 락커에 맞춰 고를 수 있는 번호를 바꾼다. 가격은 sale-form 에 알린다.
export default class extends Controller {
    static targets = ["locker", "no", "startDate", "endDate"]
    static values = { url: String, rentalId: Number, overlapMessage: String }

    async refresh() {
        const params = new URLSearchParams({ locker_id: this.lockerTarget.value })
        if (this.rentalIdValue) params.set("rental_id", this.rentalIdValue)
        if (this.hasStartDateTarget) {
            params.set("start_date", this.startDateTarget.value)
            params.set("end_date", this.endDateTarget.value)
        }

        // 빠르게 바꾸면 늦게 온 이전 응답은 버린다.
        const request = this.request = Symbol()
        const response = await fetch(`${this.urlValue}?${params}`, { headers: { "Accept": "application/json" } })
        if (!response.ok) return
        const data = await response.json()
        if (request !== this.request) return

        const selected = this.noTarget.value
        this.noTarget.innerHTML = data.options
        const option = Array.from(this.noTarget.options).find(o => o.value === selected)
        if (option && !option.disabled) {
            this.noTarget.value = selected
        } else {
            this.noTarget.selectedIndex = 0
            if (option && this.overlapMessageValue) alert(this.overlapMessageValue)
        }

        // 번호가 바뀌었으면 글자로 보여주던 번호(picked-field)도 바뀌도록 알린다.
        if (this.noTarget.value !== selected) this.noTarget.dispatchEvent(new Event("change", { bubbles: true }))

        this.dispatch("price", { detail: { price: data.price } })
    }
}
