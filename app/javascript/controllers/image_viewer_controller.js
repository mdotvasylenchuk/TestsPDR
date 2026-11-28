import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["dialog", "trigger", "image", "zoom"]

  connect() { this.triggerTarget.hidden = false }
  disconnect() { this.close() }

  open() {
    this.imageTarget.classList.remove("image-full-size")
    this.zoomTarget.setAttribute("aria-pressed", "false")
    this.dialogTarget.showModal()
  }

  close() { if (this.dialogTarget.open) this.dialogTarget.close() }
  backdrop(event) { if (event.target === this.dialogTarget) this.close() }

  zoom() {
    const expanded = this.imageTarget.classList.toggle("image-full-size")
    this.zoomTarget.setAttribute("aria-pressed", String(expanded))
  }
}
