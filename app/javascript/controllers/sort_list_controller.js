import { Controller } from "@hotwired/stimulus"

const EDGE = 60 // 화면 끝에서 이만큼 안에 들어오면 스크롤한다.

// 손잡이를 끌거나 위아래 화살표로 순서를 바꾸고 바로 저장한다. 마우스와 터치를 같이 쓴다.
export default class extends Controller {
    static targets = ["item", "status"]
    static values = { saved: String, failed: String }

    disconnect() {
        this.finish()
    }

    start(event) {
        if (event.button !== 0 || this.item) return
        event.preventDefault()

        this.item = event.currentTarget.closest("[data-sort-list-target=item]")
        this.before = this.itemTargets
        this.pointer = event.pointerId
        this.point = { x: event.clientX, y: event.clientY }
        this.item.classList.add("sorting")
        document.documentElement.classList.add("sorting-now")

        this.listeners = new AbortController()
        const { signal } = this.listeners
        document.addEventListener("pointermove", e => this.move(e), { signal })
        document.addEventListener("pointerup", e => e.pointerId === this.pointer && this.drop(), { signal })
        document.addEventListener("pointercancel", e => e.pointerId === this.pointer && this.cancel(), { signal })
        document.addEventListener("keydown", e => e.key === "Escape" && this.cancel(), { signal })
        this.scroll()
    }

    move(event) {
        if (event.pointerId !== this.pointer) return

        this.point = { x: event.clientX, y: event.clientY }
        this.place()
    }

    // 끌고 있는 것은 그대로 두고 지나친 것들을 옮긴다. 끌고 있는 것을 옮기면 터치가 끊긴다.
    place() {
        const { x, y } = this.point
        const over = document.elementFromPoint(x, y)?.closest("[data-sort-list-target=item]")
        if (!over || over === this.item || !this.element.contains(over)) return

        const items = this.itemTargets
        const from = items.indexOf(this.item), to = items.indexOf(over)
        const box = over.getBoundingClientRect()
        // 한 줄에 하나씩이면 가운데를 지나야 바꾼다. 높이가 다를 때 왔다 갔다 하지 않는다.
        if (box.width > this.element.clientWidth * 0.8 && (to > from ? y < box.top + box.height / 2 : y > box.top + box.height / 2)) return

        if (to > from) this.item.before(...items.slice(from + 1, to + 1))
        else this.item.after(...items.slice(to, from))
    }

    scroll() {
        if (!this.item) return

        const { y } = this.point
        const step = y < EDGE ? y - EDGE : Math.max(0, y - (window.innerHeight - EDGE))
        if (step) {
            window.scrollBy(0, step / 4)
            this.place()
        }
        this.frame = requestAnimationFrame(() => this.scroll())
    }

    drop() {
        const { item, before } = this
        this.finish()
        this.save(item, before)
    }

    cancel() {
        this.restore(this.before)
        this.finish()
    }

    finish() {
        this.listeners?.abort()
        cancelAnimationFrame(this.frame)
        this.item?.classList.remove("sorting")
        document.documentElement.classList.remove("sorting-now")
        this.item = null
    }

    key(event) {
        const step = { ArrowUp: -1, ArrowDown: 1 }[event.key]
        if (!step || this.item) return
        event.preventDefault()

        const before = this.itemTargets
        const item = event.currentTarget.closest("[data-sort-list-target=item]")
        const other = before[before.indexOf(item) + step]
        if (!other) return

        step < 0 ? item.after(other) : item.before(other)
        item.scrollIntoView({ block: "nearest" })
        this.save(item, before)
    }

    // 바로 옆의 것을 기준으로 알려 준다. 검색하거나 분류를 골라 일부만 보고 있어도 맞는다.
    save(item, before) {
        const items = this.itemTargets
        if (items.every((one, index) => one === before[index])) return

        const index = items.indexOf(item)
        const body = new URLSearchParams(index > 0 ? { after: items[index - 1].dataset.id } : { before: items[1].dataset.id })
        this.statusTarget.textContent = ""
        // 빨리 여러 번 바꿔도 바꾼 순서대로 저장한다.
        this.saving = (this.saving ?? Promise.resolve()).then(() => this.send(item.dataset.moveUrl, body)).then(saved => {
            this.statusTarget.textContent = saved ? this.savedValue : this.failedValue
            this.statusTarget.classList.toggle("text-danger", !saved)
            if (!saved) this.restore(before)
        })
    }

    async send(url, body) {
        try {
            const response = await fetch(url, {
                method: "PATCH", body, redirect: "error",
                headers: { "X-CSRF-Token": document.querySelector("meta[name='csrf-token']")?.content ?? "" }
            })
            return response.ok
        } catch {
            return false
        }
    }

    restore(items) {
        items[0].parentElement.append(...items)
    }
}
