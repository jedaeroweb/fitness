import { Controller } from "@hotwired/stimulus"

// 두 목록 사이에서 골라 화살표로 옮기기. 고른 사람이 있는 쪽의 화살표만 누를 수 있다.
export default class extends Controller {
    static targets = ["panel", "button"]

    // 검색하거나 옮겨서 목록이 바뀌었을 때
    panelTargetConnected() {
        this.refresh()
    }

    panelTargetDisconnected() {
        this.refresh()
    }

    toggleAll({ target }) {
        this.people(target.closest("[data-side]")).forEach(person => { person.checked = target.checked })
        this.refresh()
    }

    refresh() {
        this.panelTargets.forEach(panel => {
            const people = this.people(panel)
            const count = people.filter(person => person.checked).length
            const all = panel.querySelector("[data-all]")
            if (all) {
                all.checked = count > 0 && count === people.length
                all.indeterminate = count > 0 && count < people.length
            }
            const button = this.buttonTargets.find(item => item.dataset.from === panel.dataset.side)
            if (!button) return
            button.disabled = count === 0
            button.querySelector("[data-count]").textContent = count || ""
        })
    }

    people(panel) {
        return [...panel.querySelectorAll("input[data-person]")]
    }
}
