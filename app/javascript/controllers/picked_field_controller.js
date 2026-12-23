import { Controller } from "@hotwired/stimulus"

// 이미 정해진 값은 글자로 보여주고, x 를 누르면 다시 고를 수 있는 입력 칸(<select>, 날짜)으로 바꾼다.
// 입력 칸은 숨겨져 있을 뿐이라 값은 그대로 전송된다.
export default class extends Controller {
    static targets = ["text", "field"]

    edit() {
        this.reveal()
        this.fieldTarget.querySelector("select, input").focus()
    }

    // 다른 항목을 바꿔서 값이 달라지면 글자가 틀리게 되므로 입력 칸을 보여준다.
    reveal() {
        this.textTarget.hidden = true
        this.fieldTarget.hidden = false
    }
}
