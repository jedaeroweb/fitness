import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static targets = ["fileInput"]

    open() {
        this.fileInputTarget.click()
    }

    submit() {
        if (this.fileInputTarget.files.length === 0) return

        const form = this.fileInputTarget.closest("form")
        const formData = new FormData(form)
        // 비워 두지 않으면 사진을 지운 뒤 같은 파일을 다시 골라도 change 가 일어나지 않는다.
        this.fileInputTarget.value = ""

        fetch(form.action, {
            method: form.method || "POST",
            body: formData,
            headers: {
                "X-Requested-With": "XMLHttpRequest",
                "X-CSRF-Token": document.querySelector("meta[name='csrf-token']")?.content ?? ""
            }
        })
            .then(response => response.text())
            .then(html => {
                Turbo.renderStreamMessage(html)
            })
            .catch(error => {
                console.error("upload failed", error)
            })
    }
}
