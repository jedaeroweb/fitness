import { Controller } from "@hotwired/stimulus"

// 권한 표. 조회할 수 없으면 나머지도 할 수 없으므로 같은 줄을 맞추고, 기본값과 달라진 칸을 표시한다.
export default class extends Controller {
    change({ target }) {
        const boxes = [...target.closest("tr").querySelectorAll("input[type=checkbox]")]
        const read = boxes.find(box => box.value === "read")
        if (target === read && !read.checked) boxes.forEach(box => { box.checked = false })
        if (target !== read && target.checked) read.checked = true
        boxes.forEach(box => box.closest("label").classList.toggle("changed", String(box.checked) !== box.dataset.base))
    }
}
