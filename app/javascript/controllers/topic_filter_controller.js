import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "item", "empty", "count", "controls"]

  connect() {
    this.controlsTarget.hidden = false
    this.filter()
  }

  filter() {
    const query = this.normalize(this.inputTarget.value).split(/\s+/).filter(Boolean)
    let count = 0
    this.itemTargets.forEach(item => {
      const text = this.normalize(item.dataset.topicFilterText || item.textContent)
      item.hidden = !query.every(word => text.includes(word))
      if (!item.hidden) count++
    })
    this.emptyTarget.hidden = count > 0
    this.countTarget.textContent = query.length ? `Знайдено тем: ${count} з ${this.itemTargets.length}` : ""
  }

  normalize(text) {
    return text.toLocaleLowerCase("uk").replace(/[’'ʼ`]/g, "'").trim()
  }
}
