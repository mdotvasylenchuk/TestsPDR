import { Controller } from "@hotwired/stimulus"

// This belongs to the current document, including its Turbo visits. A full
// reload or a reopened tab has to start a new exam.
let activeExamId = null

export default class extends Controller {
  static values = {
    id: String,
    fresh: Boolean,
    abandonUrl: String,
    homeUrl: String,
    examUrl: String,
    csrfToken: String
  }

  connect() {
    this.leaving = false
    if (this.freshValue) {
      activeExamId = this.idValue
    } else if (activeExamId !== this.idValue) {
      // An earlier attempt must never be restored in a new tab or from history.
      this.leave()
      window.location.replace(this.homeUrlValue)
    }
  }

  beforeRender(event) {
    // Normal question navigation and the completed result belong to this exam.
    const nextExam = event.detail.newBody.querySelector("[data-exam-id]")
    if (nextExam?.dataset.examId !== this.idValue) this.leave()
  }

  back() {
    this.leave()
    // Old history entries may still point to another question of this attempt.
    if (window.location.pathname === this.examUrlValue) {
      window.location.replace(this.homeUrlValue)
    }
  }

  confirmUnload(event) {
    if (this.leaving) return
    event.preventDefault()
    event.returnValue = ""
  }

  restore(event) {
    if (event.persisted && this.leaving) {
      window.location.replace(this.homeUrlValue)
    }
  }

  leave() {
    if (this.leaving) return

    this.leaving = true
    if (activeExamId === this.idValue) activeExamId = null

    // A beacon survives unloading the document. The endpoint is idempotent.
    const body = new URLSearchParams({ authenticity_token: this.csrfTokenValue })
    if (!navigator.sendBeacon?.(this.abandonUrlValue, body)) {
      fetch(this.abandonUrlValue, { method: "POST", body, keepalive: true }).catch(() => {})
    }
  }
}
