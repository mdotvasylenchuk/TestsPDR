import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() { this.revealCurrent() }

  revealCurrent() {
    if (this.element.scrollWidth <= this.element.clientWidth) return
    const current = this.element.querySelector('[aria-current="step"]')
    if (!current) return
    const item = current.getBoundingClientRect()
    const strip = this.element.getBoundingClientRect()
    this.element.scrollLeft = Math.max(0, this.element.scrollLeft + item.left - strip.left - (this.element.clientWidth - item.width) / 2)
  }
}
