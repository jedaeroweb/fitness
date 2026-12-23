import { Controller } from "@hotwired/stimulus"

// 상담 목록에서 담당자 칸을 누르면 바로 바꿀 수 있는 폼을 보여준다.
export default class extends Controller {
    static targets = ["cell"]

    open(event) {
        if (event.target.closest("form")) return

        this.cellTargets.forEach(cell => {
            const active = cell === event.currentTarget
            cell.querySelector(".manager-name").hidden = active
            cell.querySelector(".counsel_manager_form").hidden = !active
        })
    }
}
