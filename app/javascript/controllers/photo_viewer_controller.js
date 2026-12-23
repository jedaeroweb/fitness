// 회원, 직원 사진을 누르면 PhotoSwipe 로 원본을 보여준다. PhotoSwipe 는 처음 누를 때만 내려받는다.
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static values = { labels: Object }

    disconnect() {
        this.viewer?.destroy()
    }

    async open(event) {
        // 새 탭으로 열기(Ctrl, Cmd, Shift 클릭)는 브라우저에 맡긴다.
        if (event.ctrlKey || event.metaKey || event.shiftKey) return
        event.preventDefault()
        if (this.opening || this.viewer) return

        this.opening = true
        const link = event.currentTarget
        try {
            const [{ default: PhotoSwipe }, photo] = await Promise.all([import("photoswipe"), this.load(link)])
            if (!this.element.isConnected) return

            const viewer = new PhotoSwipe({
                dataSource: [photo],
                bgOpacity: 0.9,
                showHideAnimationType: "fade",
                // 닫기 버튼이 사진에 묻히지 않게 위쪽에 자리를 둔다.
                padding: { top: 60, bottom: 24, left: 0, right: 0 },
                ...this.labelsValue
            })
            viewer.on("destroy", () => { this.viewer = null })
            this.viewer = viewer
            viewer.init()
        } catch {
            window.location.assign(link.href)
        } finally {
            this.opening = false
        }
    }

    // PhotoSwipe 는 원본의 가로세로 크기를 미리 알아야 한다.
    load(link) {
        return new Promise(resolve => {
            const image = new Image()
            image.onload = image.onerror = () => resolve({
                src: link.href,
                width: image.naturalWidth || 600,
                height: image.naturalHeight || 600,
                alt: link.querySelector("img")?.alt ?? ""
            })
            image.src = link.href
        })
    }
}
