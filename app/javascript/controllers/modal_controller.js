import { Controller } from "@hotwired/stimulus"
import { Modal } from "bootstrap"

export default class extends Controller {
    static targets = ["modal"]

    connect() {
    }

    // 팝업 안의 폼이 저장되면 닫는다.
    close({ detail }) {
        if (detail.success) Modal.getInstance(document.getElementById('myModal'))?.hide()
    }

    open(event) {
        event.preventDefault()

        const url = event.currentTarget.getAttribute('href')
        const modalUrl = url + (url.includes('?') ? '&popup=true' : '?popup=true')

        const container = document.getElementById('myModal')


        fetch(modalUrl)
            .then(response => response.text())
            .then(html => {
                container.innerHTML = html
                // 다 열리면 Bootstrap 이 팝업으로 포커스를 옮기므로, 그 뒤에 첫 입력 칸으로 옮긴다.
                container.addEventListener('shown.bs.modal', () => container.querySelector('[autofocus]')?.focus(), { once: true })
                Modal.getOrCreateInstance(container).show()

            })
    }
}
