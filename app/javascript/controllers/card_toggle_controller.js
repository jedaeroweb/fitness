import { Controller } from "@hotwired/stimulus"
import { writeCookie } from "cookie"

// 카드 제목을 누르면 내용을 접고 편다.
// cookie 값을 주면 그 이름의 쿠키에 상태를 적어 둔다. 서버가 읽어서 처음부터 그 상태로 그리므로 깜빡이지 않는다.
// highlight 값을 주면 눌러서 펼 때 나온 항목이 노란색에서 서서히 원래 색으로 돌아온다.
export default class extends Controller {
    static targets = ["header", "body", "icon"]
    static values = { cookie: String, highlight: Boolean }

    // 뒤로 가기나 미리 읽어 둔 화면은 예전 상태일 수 있어서 쿠키에 맞춘다.
    connect() {
        const saved = this.savedState()
        if (saved !== null) this.show(saved)
    }

    toggle() {
        const open = this.bodyTarget.hidden
        this.show(open)
        if (open && this.highlightValue) this.highlight()
        if (this.cookieValue) writeCookie(this.cookieValue, open ? 1 : 0)
        if (open) this.bodyTarget.querySelector("textarea, input")?.focus()
    }

    highlight() {
        for (const item of this.bodyTarget.children) {
            item.animate([{ backgroundColor: "rgba(255, 235, 59, .5)" }, { backgroundColor: "rgba(255, 235, 59, 0)" }], { duration: 1000, easing: "ease-out" })
        }
    }

    show(open) {
        this.bodyTarget.hidden = !open
        this.iconTarget.textContent = open ? "keyboard_arrow_up" : "keyboard_arrow_down"
        this.headerTarget.setAttribute("aria-expanded", open)
    }

    savedState() {
        if (!this.cookieValue) return null

        const saved = document.cookie.split("; ").find(cookie => cookie.startsWith(`${this.cookieValue}=`))
        return saved ? saved.endsWith("=1") : null
    }
}
