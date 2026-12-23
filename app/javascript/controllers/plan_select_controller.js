import { Controller } from "@hotwired/stimulus"

// 요금표. 누른 상품으로 강조 테두리와 진한 버튼을 옮긴다. 키보드로 버튼에 갔을 때도 같다.
export default class extends Controller {
    static targets = ["plan"]

    select({ currentTarget }) {
        this.planTargets.forEach(plan => {
            const selected = plan === currentTarget
            plan.classList.toggle("selected", selected)
            const button = plan.querySelector(".btn")
            button.classList.toggle("btn-primary", selected)
            button.classList.toggle("btn-outline-primary", !selected)
        })
    }
}
