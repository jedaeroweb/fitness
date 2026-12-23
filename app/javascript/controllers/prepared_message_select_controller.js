import { Controller } from "@hotwired/stimulus"

// 준비된 메세지 선택 팝업: 선택한 메세지의 제목과 내용을 메세지 등록 폼에 넣는다.
export default class extends Controller {
    static targets = ["list"]
    static values = { emptyMessage: String }

    rowClick(event) {
        const input = event.currentTarget.querySelector('input[type="radio"]')
        if (input) input.checked = true
    }

    async paginate(event) {
        const link = event.target.closest("a")
        if (!link || !link.getAttribute("href") || link.getAttribute("href") === "#") return
        event.preventDefault()

        const url = new URL(link.href)
        url.searchParams.set("popup", "true")
        const response = await fetch(url, { headers: { "Accept": "text/html" } })
        if (!response.ok) return

        const doc = new DOMParser().parseFromString(await response.text(), "text/html")
        const list = doc.querySelector('[data-prepared-message-select-target="list"]')
        if (list) this.listTarget.innerHTML = list.innerHTML
    }

    choose() {
        const row = this.element.querySelector('input[type="radio"]:checked')?.closest("tr")
        if (!row) {
            alert(this.emptyMessageValue)
            return
        }

        this.fill("title", row.dataset.title)
        this.fill("content", row.dataset.content)
        this.element.querySelector('[data-bs-dismiss="modal"]')?.click()
    }

    fill(name, value) {
        const field = document.querySelector(`[data-message-form-target="${name}"]`)
        if (!field) return
        field.value = value
        // 바이트 수를 다시 계산하게 한다.
        field.dispatchEvent(new Event("input", { bubbles: true }))
    }
}
