import { Controller } from "@hotwired/stimulus"

// 출입한 날을 표시하고, 날짜를 누르면 입출입 등록 폼의 날짜를 바꾸는 달력
// 날짜는 시간대 문제가 없도록 'YYYY-MM-DD' 문자열로만 다룬다.
export default class extends Controller {
    static targets = ["title", "days", "next", "input", "list"]
    static values = { dates: Array, today: String, month: String, url: String, futureText: String, attendedText: String }

    connect() {
        this.showMonthOf(this.monthValue)
    }

    get selected() {
        return this.hasInputTarget ? this.inputTarget.value.slice(0, 10) : ""
    }

    prev() {
        this.move(-1)
    }

    next() {
        this.move(1)
    }

    goToday() {
        this.select(this.todayValue)
    }

    pick(event) {
        this.select(event.currentTarget.dataset.date)
    }

    // 폼에서 날짜를 직접 고쳤을 때
    sync() {
        if (this.selected) this.showMonthOf(this.selected)
    }

    // 시간은 그대로 두고 날짜만 바꾼다.
    select(date) {
        if (this.hasInputTarget) {
            const time = this.inputTarget.value.slice(11) || "00:00:00"
            this.inputTarget.value = `${date}T${time}`
            this.highlightInput()
        }
        this.showMonthOf(date)
        this.daysTarget.querySelector(`[data-date="${date}"]`)?.focus()
    }

    // 달력을 누르면 출입시간이 바뀐 것을 알아채도록 노란색으로 잠깐 강조한다.
    highlightInput() {
        this.highlight?.cancel()
        // 마지막 모습을 적지 않으면 밝은/어두운 테마의 원래 색으로 돌아간다.
        this.highlight = this.inputTarget.animate([{ backgroundColor: "#fff3cd", color: "#212529" }], { duration: 1000, easing: "ease-out" })
    }

    move(step) {
        const month = new Date(this.year, this.month - 1 + step, 1)
        this.show(month.getFullYear(), month.getMonth() + 1)
    }

    showMonthOf(date) {
        const [year, month] = date.split("-").map(Number)
        this.show(year, month)
    }

    show(year, month) {
        this.year = year
        this.month = month
        const prefix = `${year}-${String(month).padStart(2, "0")}`
        this.loadList(prefix)
        this.titleTarget.textContent = new Date(year, month - 1).toLocaleDateString(document.documentElement.lang, { year: "numeric", month: "long" })
        this.nextTarget.disabled = prefix >= this.todayValue.slice(0, 7)

        const blanks = new Date(year, month - 1, 1).getDay()
        const last = new Date(year, month, 0).getDate()
        const attended = new Set(this.datesValue)
        const rows = []
        // 달마다 높이가 달라지지 않게 항상 6주를 그린다.
        for (let cell = 0; cell < 42; cell++) {
            if (cell % 7 === 0) rows.push(document.createElement("tr"))
            const td = document.createElement("td")
            td.className = "p-1"
            const day = cell - blanks + 1
            const button = this.dayButton(day >= 1 && day <= last ? day : null, prefix, attended)
            td.append(button)
            // disabled 버튼은 마우스 이벤트를 받지 않아서 커서와 설명은 칸에 준다.
            if (button.dataset.future) {
                td.style.cursor = "not-allowed"
                td.title = this.futureTextValue
            }
            rows.at(-1).append(td)
        }
        this.daysTarget.replaceChildren(...rows)
    }

    // 달이 바뀌었을 때만 그 달의 입출입 목록을 불러온다.
    loadList(month) {
        if (month === this.monthValue) return
        this.monthValue = month
        this.listTarget.src = `${this.urlValue}?month=${month}`
    }

    dayButton(day, prefix, attended) {
        const button = document.createElement("button")
        button.type = "button"
        button.className = "btn btn-sm w-100 px-0"
        if (!day) {
            button.classList.add("invisible")
            button.disabled = true
            button.textContent = "0"
            return button
        }

        const date = `${prefix}-${String(day).padStart(2, "0")}`
        const isAttended = attended.has(date)
        const isSelected = date === this.selected
        button.textContent = day
        button.dataset.date = date
        button.dataset.action = "check-in-calendar#pick"
        if (date > this.todayValue) {
            button.disabled = true
            button.dataset.future = true
            button.classList.add("opacity-25")
            button.style.borderColor = "transparent"
        }
        button.setAttribute("aria-pressed", isSelected)
        if (isAttended) {
            button.dataset.attended = true
            button.title = this.attendedTextValue
        }
        if (isAttended) button.classList.add("btn-success")
        else if (isSelected) button.classList.add("btn-primary")
        // 출입한 날을 골라도 초록색은 남기고 테두리로 선택을 보여준다.
        if (isAttended && isSelected) button.classList.add("border", "border-3", "border-primary")
        if (date === this.todayValue) button.classList.add("fw-bold", "text-decoration-underline")
        return button
    }
}
