import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "toggle"]

  connect() { this.toggleTarget.hidden = false }

  toggle() { this.setVisibility(this.inputTarget.type === "password") }
  hide() { this.setVisibility(false) }

  setVisibility(visible) {
    this.inputTarget.type = visible ? "text" : "password"
    this.toggleTarget.textContent = visible ? "Сховати" : "Показати"
    this.toggleTarget.setAttribute("aria-pressed", String(visible))
  }
}
