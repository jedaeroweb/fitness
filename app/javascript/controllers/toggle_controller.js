import { Controller } from "@hotwired/stimulus"

// 체크했을 때만 내용을 보여준다.
export default class extends Controller {
    static targets = ["source", "content"]

    connect() {
        this.refresh()
    }

    refresh() {
        this.contentTarget.hidden = !this.sourceTarget.checked
    }
}
