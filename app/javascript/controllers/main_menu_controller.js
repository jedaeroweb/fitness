import { Controller } from "@hotwired/stimulus"

// 왼쪽 메뉴
export default class extends Controller {
    // 관리자메뉴가 길어서 지금 메뉴가 가려져 있으면 보이는 곳까지 내린다.
    connect() {
        const active = [...this.element.querySelectorAll("li.active")].at(-1)
        if (!active) return

        const bottom = active.offsetTop + active.offsetHeight
        // 아래쪽에 붙어 있는 지점 이동 버튼에 가려지는 만큼은 뺀다.
        const height = this.element.clientHeight - (this.element.querySelector(".branch-switch")?.offsetHeight ?? 0)
        if (bottom > height) this.element.scrollTop = bottom - height / 2
    }

    // 좁은 화면에서 메뉴를 연 채로 옮기면, 뒤로 왔을 때 열린 메뉴가 남지 않게 한다.
    reset() {
        this.element.classList.remove("show", "showing", "hiding")
        document.querySelectorAll(".offcanvas-backdrop").forEach(backdrop => backdrop.remove())
        document.body.style.removeProperty("overflow")
        document.body.style.removeProperty("padding-right")
    }
}
