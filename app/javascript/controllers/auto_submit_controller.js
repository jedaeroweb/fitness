import { Controller } from "@hotwired/stimulus"
import { writeCookie } from "cookie"

// 고르면 바로 검색한다.
export default class extends Controller {
    submit() {
        this.element.requestSubmit()
    }

    // 저장하지 못했으면 스위치를 원래대로 돌린다.
    revert({ detail }) {
        if (!detail.success) this.element.reset()
    }

    // 날짜를 키보드로 적는 동안(0002년, 0020년...)에는 보내지 않는다.
    submitIfValid() {
        if (this.element.checkValidity()) this.submit()
    }

    // 글자처럼 보이는 날짜 칸의 어디를 눌러도 달력을 연다.
    openPicker({ target }) {
        try { target.showPicker() } catch { /* 지원하지 않는 브라우저에서는 직접 적는다. */ }
    }

    // 체크한 상태를 쿠키에 적고 다시 검색한다.
    remember({ target, params }) {
        writeCookie(params.cookie, target.checked ? 1 : 0)
        // 뒤로 가기 했을 때 예전 목록이 나오지 않게 한다.
        window.Turbo?.cache.clear()
        this.submit()
    }
}
