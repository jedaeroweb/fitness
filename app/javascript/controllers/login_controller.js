// app/javascript/controllers/login_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static targets = ["noSnsLogin","snsLogin","noSnsIdParent"]
    static values = { rememberConfirm: String }
    connect() {
        // 페이지 로드 시 체크박스 해제
        const checkbox = this.element.querySelector('input[type="checkbox"]')
        if (checkbox) checkbox.checked = false
    }

    toggle() {
        this.noSnsLoginTarget.classList.remove('d-none')
        this.snsLoginTarget.classList.add('d-none')
        this.noSnsIdParentTarget.classList.add('d-none')
        this.noSnsLoginTarget.querySelector('input:not([type=hidden]), select')?.focus()
    }


    handleRememberMe(event) {
        if (event.target.checked) {
            const confirmed = confirm(this.rememberConfirmValue)
            if (!confirmed) {
                event.target.checked = false
            }
        }
    }
}
