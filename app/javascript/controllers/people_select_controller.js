import { Controller } from "@hotwired/stimulus"

// 여러 페이지에 걸친 목록에서 고르기. 페이지를 옮겨도 고른 것이 남는다.
// mode(전체, 홀수, 짝수 페이지)로 한꺼번에 고르고, 거기서 따로 뺀 것(unselected)과 더한 것(selected)을 기억한다.
export default class extends Controller {
    static targets = ["page", "person", "header", "everyone", "pages", "none", "some", "count", "fields", "submit"]
    static values = { total: Number, perPage: Number }

    initialize() {
        this.reset("")
    }

    connect() {
        this.refresh()
    }

    // 페이지를 옮기면 새 목록에 고른 상태를 다시 표시한다.
    pageTargetConnected() {
        this.refresh()
    }

    reset(mode) {
        this.mode = mode
        this.selected = new Set()
        this.unselected = new Set()
    }

    chooseEveryone(event) {
        this.reset(event.target.checked ? "all" : "")
        if (this.hasPagesTarget) this.pagesTarget.value = ""
        this.refresh()
    }

    choosePages(event) {
        this.reset(event.target.value)
        this.everyoneTarget.checked = false
        this.refresh()
    }

    choosePage(event) {
        this.personTargets.forEach(person => this.set(person.value, event.target.checked))
        this.refresh()
    }

    choose(event) {
        this.set(event.target.value, event.target.checked)
        this.refresh()
    }

    clickRow(event) {
        if (event.target.closest("a, input")) return

        event.currentTarget.querySelector("input[type=checkbox]")?.click()
    }

    set(id, checked) {
        const [add, remove] = checked ? [this.selected, this.unselected] : [this.unselected, this.selected]
        remove.delete(id)
        if (this.pageChosen !== checked) add.add(id)
    }

    // 지금 보고 있는 페이지가 mode 로 골라져 있는지
    get pageChosen() {
        const odd = Number(this.pageTarget.dataset.page) % 2 === 1
        return this.mode === "all" || (this.mode === "odd" && odd) || (this.mode === "even" && !odd)
    }

    get count() {
        let base = 0
        if (this.mode === "all") base = this.totalValue
        if (this.mode === "odd" || this.mode === "even") {
            for (let start = this.mode === "odd" ? 0 : this.perPageValue; start < this.totalValue; start += this.perPageValue * 2) {
                base += Math.min(this.perPageValue, this.totalValue - start)
            }
        }
        return base + this.selected.size - this.unselected.size
    }

    refresh() {
        if (!this.hasSubmitTarget || !this.hasPageTarget) return

        this.personTargets.forEach(person => {
            person.checked = this.selected.has(person.value) || (this.pageChosen && !this.unselected.has(person.value))
        })
        this.headerTarget.checked = this.personTargets.length > 0 && this.personTargets.every(person => person.checked)

        const count = this.count
        this.countTarget.textContent = count.toLocaleString()
        this.noneTarget.hidden = count > 0
        this.someTarget.hidden = count === 0
        this.submitTarget.disabled = count === 0
        this.fieldsTarget.replaceChildren(
            this.field("select_mode", this.mode),
            ...[...this.selected].map(id => this.field("select_ids[]", id)),
            ...[...this.unselected].map(id => this.field("unselect_ids[]", id))
        )
    }

    field(name, value) {
        const input = document.createElement("input")
        Object.assign(input, { type: "hidden", name, value })
        return input
    }
}
