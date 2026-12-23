import { Controller } from "@hotwired/stimulus"

// 회원 검색 폼: 고른 조건에 맞는 입력칸만 보여준다.
export default class extends Controller {
    static targets = ["userType", "product", "locker", "rentOption", "payment", "status", "reference", "period",
                      "field", "word", "birthday", "birthdayType", "birthdayInput"]

    connect() {
        this.update()
    }

    update() {
        const status = this.statusTarget.value !== ""
        const product = this.productTargets.some(select => select.value !== "")
        this.show(this.periodTarget, status)
        this.show(this.referenceTarget, product && !status)
        this.show(this.rentOptionTarget, this.lockerTarget.value !== "")
        this.show(this.paymentTarget, this.userTypeTarget.value !== "free")

        const birthday = this.fieldTarget.value === "birthday"
        this.show(this.wordTarget, !birthday)
        this.show(this.birthdayTarget, birthday)
        const type = this.birthdayTypeTargets.find(radio => radio.checked)?.value
        this.birthdayInputTargets.forEach(input => this.show(input, input.dataset.type === type))
    }

    // 숨긴 칸은 검색 조건으로 보내지 않는다.
    show(element, visible) {
        element.hidden = !visible
        element.disabled = !visible
    }
}
