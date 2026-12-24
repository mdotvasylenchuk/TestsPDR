import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "toggle", "show", "hide"]

  connect() { this.toggleTarget.hidden = false }

  toggle() { this.setVisibility(this.inputTarget.type === "password") }
  hide() { this.setVisibility(false) }

  setVisibility(visible) {
    this.inputTarget.type = visible ? "text" : "password"
    const label = visible ? "Сховати пароль" : "Показати пароль"
    this.toggleTarget.setAttribute("aria-label", label)
    this.toggleTarget.title = label
    this.showTarget.hidden = visible
    this.hideTarget.hidden = !visible
    this.toggleTarget.setAttribute("aria-pressed", String(visible))
  }
}
