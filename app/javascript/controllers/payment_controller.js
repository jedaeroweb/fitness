import { Controller } from "@hotwired/stimulus"

// 결제방법: 혼합이면 카드/현금 칸을 열고, 두 금액의 합을 가격에 맞춘다. 종료 화면에서는 환불금액에도 쓴다.
export default class extends Controller {
    static targets = ["price", "method", "mix", "card", "cash", "layer"]
    static values = { all: Number, calculated: Number }

    change() {
        this.mixTarget.hidden = this.methodTarget.value !== "mix"
        this.sync()
    }

    sync() {
        this.cardTarget.value = this.price
        this.cashTarget.value = 0
    }

    fillCash() {
        this.cashTarget.value = Math.max(this.price - Number(this.cardTarget.value), 0)
    }

    fillCard() {
        this.cardTarget.value = Math.max(this.price - Number(this.cashTarget.value), 0)
    }

    toggle(event) {
        this.layerTarget.hidden = !event.currentTarget.checked
    }

    selectType(event) {
        const type = event.currentTarget.value
        if (type === "etc") {
            this.priceTarget.focus()
        } else {
            this.priceTarget.value = type === "all" ? this.allValue : this.calculatedValue
        }
        this.sync()
    }

    get price() {
        return Number(this.priceTarget.value)
    }
}
