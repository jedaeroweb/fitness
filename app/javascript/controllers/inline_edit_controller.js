import { Controller } from "@hotwired/stimulus"

// 값을 누르면 그 자리에서 입력 칸으로 바뀐다. Enter 나 체크로 저장하고, Esc 나 X 로 그만둔다.
export default class extends Controller {
    static targets = ["display", "form", "input", "error"]
    static values = { original: String }

    open() {
        this.show(true)
        this.inputTarget.focus()
        if (this.inputTarget.type !== "date") this.inputTarget.select()
    }

    cancel(event) {
        event.preventDefault()
        this.inputTarget.value = this.originalValue
        if (this.hasErrorTarget) this.errorTarget.remove()
        this.inputTarget.classList.remove("is-invalid")
        this.show(false)
        this.displayTarget.focus()
    }

    show(editing) {
        this.displayTarget.hidden = editing
        this.formTarget.hidden = !editing
        this.element.classList.toggle("editing", editing)
    }
}
