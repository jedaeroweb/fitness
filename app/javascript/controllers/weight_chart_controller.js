import { Controller } from "@hotwired/stimulus"

const HEIGHT = 260
const PAD = { top: 20, right: 52, bottom: 28, left: 44 }

// 몸무게 선 그래프. points 는 [["2026-12-01", 70.5], ...] 이고 날짜 간격대로 놓는다.
export default class extends Controller {
    static targets = ["plot", "tip"]
    static values = { points: Array }

    connect() {
        this.points = this.pointsValue.map(([date, weight]) => ({ time: Date.parse(date), weight }))
        this.observer = new ResizeObserver(() => this.draw())
        this.observer.observe(this.element)
    }

    disconnect() {
        this.observer.disconnect()
    }

    draw() {
        const width = this.element.clientWidth
        if (!width || width === this.width) return
        this.width = width
        this.leave()

        const first = this.points[0].time, last = this.points.at(-1).time
        const right = width - PAD.right, bottom = HEIGHT - PAD.bottom
        const ticks = this.weightTicks()
        const low = ticks[0], high = ticks.at(-1)
        const x = time => PAD.left + (time - first) / (last - first) * (right - PAD.left)
        const y = weight => bottom - (weight - low) / (high - low) * (bottom - PAD.top)
        this.points.forEach(point => Object.assign(point, { x: x(point.time), y: y(point.weight) }))

        const svg = this.node("svg", { width, height: HEIGHT, "aria-hidden": true })
        const digits = ticks.some(tick => tick % 1) ? 1 : 0
        ticks.forEach(tick => {
            svg.append(this.node("line", { class: "grid", x1: PAD.left, x2: right, y1: y(tick), y2: y(tick) }))
            svg.append(this.node("text", { x: PAD.left - 8, y: y(tick) + 4, "text-anchor": "end" }, tick.toFixed(digits)))
        })
        this.dateTicks(first, last, right - PAD.left).forEach(time => {
            svg.append(this.node("text", { x: x(time), y: HEIGHT - 6, "text-anchor": "middle" }, this.dateText(time, last - first)))
        })

        this.cross = this.node("line", { class: "cross", y1: PAD.top, y2: bottom, visibility: "hidden" })
        svg.append(this.cross)
        svg.append(this.node("path", { class: "weight", d: this.points.map((p, i) => `${i ? "L" : "M"}${p.x},${p.y}`).join("") }))
        // 점이 많으면 선이 가려지므로 마지막 점만 찍는다.
        const dots = this.points.length > 40 ? this.points.slice(-1) : this.points
        dots.forEach(p => svg.append(this.node("circle", { class: "dot", cx: p.x, cy: p.y, r: 4 })))
        const end = this.points.at(-1)
        svg.append(this.node("text", { class: "end", x: end.x + 10, y: end.y + 4 }, end.weight))
        this.focusDot = this.node("circle", { class: "dot", r: 6, visibility: "hidden" })
        svg.append(this.focusDot)
        this.plotTarget.replaceChildren(svg)
    }

    // 가장 가까운 측정일을 고른다.
    point(event) {
        const left = event.clientX - this.element.getBoundingClientRect().left
        this.select(this.points.reduce((best, p, i) => Math.abs(p.x - left) < Math.abs(this.points[best].x - left) ? i : best, 0))
    }

    key(event) {
        const last = this.points.length - 1
        const current = this.index ?? last + 1
        const next = { ArrowLeft: current - 1, ArrowRight: current + 1, Home: 0, End: last }[event.key]
        if (event.key === "Escape") this.leave()
        if (next === undefined) return
        event.preventDefault()
        this.select(Math.max(0, Math.min(last, next)))
    }

    select(index) {
        this.index = index
        const { x, y, time, weight } = this.points[index]
        this.set(this.cross, { x1: x, x2: x, visibility: "visible" })
        this.set(this.focusDot, { cx: x, cy: y, visibility: "visible" })
        const value = document.createElement("strong")
        value.textContent = `${weight}kg`
        const date = document.createElement("span")
        date.textContent = this.format(time, { year: "numeric", month: "long", day: "numeric" })
        this.tipTarget.replaceChildren(value, date)
        this.tipTarget.hidden = false
        const half = this.tipTarget.offsetWidth / 2
        this.tipTarget.style.left = `${Math.max(half, Math.min(this.width - half, x))}px`
        // 위쪽 자리가 모자라면 점 아래에 둔다.
        const above = y - this.tipTarget.offsetHeight - 12
        this.tipTarget.style.top = `${above < 0 ? y + 12 : above}px`
    }

    leave() {
        this.index = undefined
        this.tipTarget.hidden = true
        this.cross?.setAttribute("visibility", "hidden")
        this.focusDot?.setAttribute("visibility", "hidden")
    }

    // 눈금이 3~6개가 되는 간격. 변화가 없어도 위아래를 조금 띄운다.
    weightTicks() {
        const weights = this.points.map(p => p.weight)
        const min = Math.min(...weights), max = Math.max(...weights)
        const step = [0.5, 1, 2, 5, 10, 20, 50, 100].find(size => (max - min) / size <= 4)
        let from = Math.floor(min / step), to = Math.ceil(max / step)
        if (from === to) { from--; to++ }
        return Array.from({ length: to - from + 1 }, (_, i) => (from + i) * step)
    }

    dateTicks(first, last, width) {
        const day = 86400000
        const count = Math.max(1, Math.min(Math.floor(width / 90), Math.round((last - first) / day)))
        return Array.from({ length: count + 1 }, (_, i) => first + Math.round((last - first) * i / count / day) * day)
    }

    dateText(time, range) {
        return this.format(time, range > 300 * 86400000 ? { year: "2-digit", month: "short" } : { month: "numeric", day: "numeric" })
    }

    format(time, options) {
        return new Date(time).toLocaleDateString(document.documentElement.lang, { ...options, timeZone: "UTC" })
    }

    node(name, attributes, text) {
        const node = document.createElementNS("http://www.w3.org/2000/svg", name)
        this.set(node, attributes)
        if (text !== undefined) node.textContent = text
        return node
    }

    set(node, attributes) {
        Object.entries(attributes).forEach(([key, value]) => node.setAttribute(key, value))
    }
}
