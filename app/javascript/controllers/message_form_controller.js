import { Controller } from "@hotwired/stimulus"

// 메세지 등록 폼: 전송형태/받을사람에 따른 화면 전환, 내용 바이트 수와 문자 종류 표시, 이미지 첨부
export default class extends Controller {
    static targets = ["type", "sendAll", "users", "smsOnly", "userLink", "title", "content", "bytes", "kind",
        "picture", "pictureCache", "preview", "pictureRemove", "previewTitle", "previewContent"]
    static values = { smsMax: Number }

    connect() {
        this.update()
        this.count()
    }

    disconnect() {
        this.revokePreview()
    }

    update() {
        const type = { 1: "sms", 2: "push", 3: "wapos" }[this.checked(this.typeTargets)] || "sms"
        if (this.hasUsersTarget) this.usersTarget.hidden = this.checked(this.sendAllTargets) === "1"
        this.smsOnlyTargets.forEach(el => { el.hidden = type === "push" })

        if (!this.hasUserLinkTarget) return
        const url = new URL(this.userLinkTarget.href)
        url.searchParams.set("type", type)
        this.userLinkTarget.href = url.toString()
    }

    // 오른쪽 미리보기
    show() {
        this.previewTitleTarget.textContent = this.titleTarget.value
        this.previewContentTarget.textContent = this.contentTarget.value
    }

    count() {
        this.show()
        const bytes = Array.from(this.contentTarget.value).reduce((sum, char) => sum + (char.codePointAt(0) > 127 ? 2 : 1), 0)
        this.bytesTarget.textContent = bytes
        this.kindTarget.textContent = this.hasPicture() ? "MMS" : (bytes > this.smsMaxValue ? "LMS" : "SMS")
    }

    changePicture() {
        this.revokePreview()
        this.pictureCacheTarget.value = ""
        const file = this.pictureTarget.files[0]
        if (file) this.previewUrl = URL.createObjectURL(file)
        this.previewTarget.src = this.previewUrl || ""
        this.previewTarget.hidden = !file
        this.pictureRemoveTarget.hidden = !file
        this.count()
    }

    removePicture() {
        this.pictureTarget.value = ""
        this.changePicture()
    }

    hasPicture() {
        return this.pictureTarget.files.length > 0 || this.pictureCacheTarget.value !== ""
    }

    revokePreview() {
        if (this.previewUrl) URL.revokeObjectURL(this.previewUrl)
        this.previewUrl = null
    }

    checked(inputs) {
        return inputs.find(input => input.checked)?.value
    }
}
