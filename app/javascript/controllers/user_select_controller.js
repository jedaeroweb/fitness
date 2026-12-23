import { Controller } from "@hotwired/stimulus"

// 사용자 선택 팝업 (admin/users/select)
// - 검색 / 페이지 이동을 fetch 로 받아서 목록 영역만 교체 (새로고침 없음)
// - 페이지를 넘겨도 체크한 사용자를 기억
// - 선택 버튼을 누르면 메시지 폼의 #select_user_layer .users_input 에 표시
export default class extends Controller {
    static targets = ["list", "item", "checkAll"]
    static values = { multiple: Boolean, type: String, messages: Object }

    connect() {
        // id => { id, name, phone, hasToken }
        this.selected = new Map()

        // 이미 폼에 선택되어 있는 사용자는 선택된 상태로 시작
        document.querySelectorAll('#select_user_layer .users_input [data-user-id]').forEach(el => {
            this.selected.set(el.dataset.userId, {
                id: el.dataset.userId,
                name: el.dataset.name,
                phone: el.dataset.phone,
                hasToken: el.dataset.hasToken === "true"
            })
        })
        this.restoreChecks()
    }

    // 페이지 링크 클릭
    paginate(event) {
        const link = event.target.closest("a")
        if (!link || !link.getAttribute("href") || link.getAttribute("href") === "#") return

        event.preventDefault()
        this.load(link.href)
    }

    // 검색 폼 전송
    search(event) {
        event.preventDefault()

        const form = event.target
        const url = new URL(form.action, window.location.origin)
        new FormData(form).forEach((value, key) => url.searchParams.set(key, value))
        url.searchParams.delete("page")
        this.load(url.toString())
    }

    async load(href) {
        const url = new URL(href, window.location.origin)
        url.searchParams.set("popup", "true")

        const response = await fetch(url, { headers: { "Accept": "text/html" } })
        if (!response.ok) {
            alert(this.t("failed_to_load_list"))
            return
        }

        const html = await response.text()
        const doc = new DOMParser().parseFromString(html, "text/html")
        const newList = doc.querySelector('[data-user-select-target="list"]')
        if (!newList) return

        this.listTarget.innerHTML = newList.innerHTML
        this.restoreChecks()
    }

    // 행 아무 곳이나 클릭해도 선택/해제
    rowClick(event) {
        // input 을 직접 클릭한 경우는 change 이벤트가 처리
        if (event.target.closest("input, a, button, label")) return

        const input = event.currentTarget.querySelector('input[name="id[]"]')
        if (!input) return

        if (input.type === "radio") {
            if (input.checked) return
            input.checked = true
        } else {
            input.checked = !input.checked
        }
        input.dispatchEvent(new Event("change", { bubbles: true }))
    }

    // 체크박스/라디오 변경
    toggle(event) {
        const input = event.target

        if (!this.multipleValue) this.selected.clear()

        if (input.checked) {
            this.selected.set(input.value, this.userFromInput(input))
        } else {
            this.selected.delete(input.value)
        }
        this.syncCheckAll()
    }

    // 전체 선택 (현재 페이지)
    toggleAll(event) {
        const checked = event.target.checked
        this.itemTargets.forEach(input => {
            input.checked = checked
            if (checked) {
                this.selected.set(input.value, this.userFromInput(input))
            } else {
                this.selected.delete(input.value)
            }
        })
    }

    // 선택 완료 → 폼에 표시
    selectUsers(event) {
        event.preventDefault()

        if (this.selected.size === 0) {
            alert(this.t("no_selected_user"))
            return
        }

        const container = document.querySelector("#select_user_layer .users_input")
        if (container) {
            container.innerHTML = ""
            this.selected.forEach(user => container.appendChild(this.buildSelectedUser(user)))
        }

        // 다른 폼(상담 등록 등)에서 선택한 사용자를 받을 수 있게 알린다.
        this.dispatch("selected", { detail: { users: Array.from(this.selected.values()) } })

        const modalEl = this.element.closest(".modal")
        const closeBtn = modalEl && modalEl.querySelector('[data-bs-dismiss="modal"]')
        if (closeBtn) closeBtn.click()
    }

    // ---- private ----

    t(key) {
        return (this.messagesValue && this.messagesValue[key]) || key
    }

    userFromInput(input) {
        return {
            id: input.value,
            name: input.dataset.name,
            phone: input.dataset.phone,
            hasToken: input.dataset.hasToken === "true"
        }
    }

    restoreChecks() {
        this.itemTargets.forEach(input => {
            input.checked = this.selected.has(input.value)
        })
        this.syncCheckAll()
    }

    syncCheckAll() {
        if (!this.hasCheckAllTarget) return
        const items = this.itemTargets
        this.checkAllTarget.checked = items.length > 0 && items.every(input => input.checked)
    }

    // 폼에 들어갈 선택된 사용자 표시 (+ hidden input)
    buildSelectedUser(user) {
        const isPush = this.typeValue === "push"
        const hasPhone = Boolean(user.phone && user.phone.trim() !== "")
        const valid = isPush ? user.hasToken : (hasPhone || (this.typeValue === "wapos" && user.hasToken))

        const span = document.createElement("span")
        span.className = `select_user ${valid ? "text-success" : "text-danger"}`
        span.dataset.userId = user.id
        span.dataset.name = user.name || ""
        span.dataset.phone = user.phone || ""
        span.dataset.hasToken = user.hasToken

        span.appendChild(document.createTextNode(user.name || ""))

        if (valid) {
            const hidden = document.createElement("input")
            hidden.type = "hidden"
            hidden.name = "user[]"
            hidden.value = user.id
            span.appendChild(hidden)
        } else {
            span.appendChild(document.createTextNode(` (${this.t(isPush ? "token_empty" : "phone_empty")})`))
        }

        const remove = document.createElement("button")
        remove.type = "button"
        remove.className = "material-icons"
        remove.textContent = "close"
        remove.setAttribute("aria-label", `${user.name} ${this.t("remove")}`)
        remove.dataset.action = "selected-users#remove"
        span.appendChild(remove)

        return span
    }
}
