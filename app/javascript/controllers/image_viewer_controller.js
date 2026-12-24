import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["dialog", "trigger", "image", "zoom", "zoomIn", "zoomOut"]

  connect() { this.triggerTarget.hidden = false }
  disconnect() { this.close() }

  open() {
    this.imageTarget.classList.remove("image-full-size")
    this.updateZoom(false)
    this.dialogTarget.showModal()
  }

  close() { if (this.dialogTarget.open) this.dialogTarget.close() }
  backdrop(event) { if (event.target === this.dialogTarget) this.close() }

  zoom() {
    const expanded = this.imageTarget.classList.toggle("image-full-size")
    this.updateZoom(expanded)
  }

  updateZoom(expanded) {
    this.zoomTarget.setAttribute("aria-pressed", String(expanded))
    const label = expanded ? "Вмістити на екрані" : "Оригінальний розмір"
    this.zoomTarget.setAttribute("aria-label", label)
    this.zoomTarget.title = label
    this.zoomInTarget.hidden = expanded
    this.zoomOutTarget.hidden = !expanded
  }
}
