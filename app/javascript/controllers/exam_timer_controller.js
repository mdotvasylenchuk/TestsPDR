import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["display", "form"]
  static values = { expiresAt: String, serverNow: String }

  connect() {
    this.deadline = Date.parse(this.expiresAtValue)
    this.offset = Date.parse(this.serverNowValue) - Date.now()
    this.expiring = false
    this.tick()
    if (!this.expiring) this.interval = setInterval(() => this.tick(), 250)
  }

  disconnect() {
    clearInterval(this.interval)
  }

  tick() {
    const now = Date.now() + this.offset
    const seconds = Math.max(0, Math.ceil((this.deadline - now) / 1000))
    const minutes = Math.floor(seconds / 60).toString().padStart(2, "0")
    this.displayTarget.textContent = `${minutes}:${(seconds % 60).toString().padStart(2, "0")}`
    this.displayTarget.classList.toggle("exam-timer-warning", seconds <= 60)
    if (seconds === 0 && !this.expiring) {
      this.expiring = true
      clearInterval(this.interval)
      this.formTarget.requestSubmit()
    }
  }
}
