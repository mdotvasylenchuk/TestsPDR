import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["option", "submit"]
  static values = { autoSubmit: Boolean }

  connect() {
    this.enable()
    if (this.autoSubmitValue) this.submitTarget.classList.add("hidden")
  }

  enable() {
    this.submitTarget.disabled = !this.optionTargets.some(option => option.checked)
  }

  choose() {
    this.enable()
    if (this.autoSubmitValue && !this.submitTarget.disabled) {
      this.element.requestSubmit(this.submitTarget)
    }
  }
}
