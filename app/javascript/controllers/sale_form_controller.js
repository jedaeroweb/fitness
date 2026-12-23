import { Controller } from "@hotwired/stimulus"

// 판매 폼(락커 대여, 수강) 공통: 회원 선택, 기간에 따른 종료일, 할인과 판매가격
export default class extends Controller {
    static targets = ["userId", "submit", "quantity", "unit", "startDate", "endDate", "originalPrice", "dcRate", "dcPrice", "price"]
    // zeroPrice 는 화면 언어로 적은 0원. 숫자만 바꿔서 쓴다.
    // unitPrice 는 period(기본 1) 만큼의 가격, unit 은 month/week/day/count(횟수)
    static values = { unitPrice: Number, period: { type: Number, default: 1 }, unit: { type: String, default: "month" }, editing: Boolean, zeroPrice: String }

    // 왼쪽 회원 영역이 바뀔 때마다 고른 회원을 폼에 넣는다. 고르지 않았으면 등록할 수 없다.
    setUser(event) {
        if (event.target.id !== "sale_user" || !this.hasUserIdTarget) return
        const userId = event.target.querySelector("[data-user-id]")?.dataset.userId || ""
        this.userIdTarget.value = userId
        this.submitTarget.disabled = !userId
    }

    // 상품을 <select> 에서 고르면 그 가격과 기간으로 바꾼다.
    chooseProduct(event) {
        const { price, period, quantity, unit, unitLabel } = event.target.selectedOptions[0].dataset
        this.unitPriceValue = Number(price || 0)
        if (price) {
            this.periodValue = Number(period)
            this.unitValue = unit
            this.unitTarget.textContent = unitLabel
            this.quantityTarget.min = this.quantityTarget.step = period
            this.quantityTarget.value = quantity
        }
        this.changePeriod()
    }

    setUnitPrice(event) {
        if (event.detail.price === this.unitPriceValue) return
        this.unitPriceValue = event.detail.price
        this.calculate()
    }

    changePeriod() {
        const end = this.endOfPeriod(this.startDateTarget.value, Number(this.quantityTarget.value), this.unitValue)
        if (end) this.endDateTarget.value = end
        this.calculate()
        this.dispatch("period")
    }

    // 원가격에서 할인을 빼서 판매가격을 정한다. 수정할 때는 할인을 직접 바꾼 경우에만 판매가격을 바꾼다.
    calculate(event) {
        const original = Math.round(this.unitPriceValue * Number(this.quantityTarget.value) / this.periodValue)
        this.originalPriceTarget.textContent = this.zeroPriceValue.replace("0", original.toLocaleString())
        if (this.editingValue && !event) return

        const discount = Math.floor(original * Number(this.dcRateTarget.value) / 100) + Number(this.dcPriceTarget.value)
        this.priceTarget.value = Math.max(original - discount, 0)
        this.priceTarget.dispatchEvent(new Event("input", { bubbles: true }))
    }

    // 1월 31일에서 한 달 뒤처럼 없는 날짜는 그 달 말일로 맞춘다. (서버의 months_since 와 같다)
    endOfPeriod(start, quantity, unit) {
        const [year, month, day] = start.split("-").map(Number)
        if (!year || !quantity) return null
        // 횟수는 기간이 아니라서 6개월로 둔다. (Enroll::COUNT_MONTHS)
        const months = unit === "count" ? 6 : quantity
        const end = unit === "month" || unit === "count"
            ? new Date(year, month - 1 + months, Math.min(day, new Date(year, month + months, 0).getDate()) - 1)
            : new Date(year, month - 1, day + quantity * (unit === "week" ? 7 : 1) - 1)
        return [end.getFullYear(), end.getMonth() + 1, end.getDate()].map(n => String(n).padStart(2, "0")).join("-")
    }
}
