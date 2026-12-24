import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

function controller(name, globals = {}) {
  const source = readFileSync(new URL(`../../app/javascript/controllers/${name}_controller.js`, import.meta.url), "utf8")
    .replace(/^import[^\n]*\n/, "").replace("export default class", "Subject = class")
  const context = vm.createContext({ Controller: class {}, Subject: null, ...globals })
  vm.runInContext(source, context)
  return new context.Subject()
}

test("topic search matches all words, ignores apostrophe styles and can be cleared", () => {
  const subject = controller("topic_filter")
  subject.inputTarget = { value: "об'єкта 12" }
  subject.itemTargets = ["12 Об’їзд об’єкта", "13 Загальні положення"].map(textContent => ({ textContent, hidden: false, dataset: {} }))
  subject.countTarget = { textContent: "" }
  subject.emptyTarget = { hidden: true }
  subject.controlsTarget = { hidden: true }
  subject.connect()
  assert.equal(subject.controlsTarget.hidden, false)
  assert.equal(subject.itemTargets[0].hidden, false)
  assert.equal(subject.itemTargets[1].hidden, true)
  assert.equal(subject.countTarget.textContent, "Знайдено тем: 1 з 2")
  subject.inputTarget.value = "немає збігів"
  subject.filter()
  assert.equal(subject.emptyTarget.hidden, false)
  subject.inputTarget.value = ""
  subject.filter()
  assert(subject.itemTargets.every(item => !item.hidden))
  assert.equal(subject.emptyTarget.hidden, true)
})

test("question strip reveals the current question horizontally without scrolling the page", () => {
  const subject = controller("question_strip")
  subject.element = {
    scrollWidth: 1000, clientWidth: 320, scrollLeft: 0,
    querySelector: () => ({ getBoundingClientRect: () => ({ left: 660, width: 44 }) }),
    getBoundingClientRect: () => ({ left: 16 })
  }
  subject.connect()
  assert.equal(subject.element.scrollLeft, 506)
  subject.element.scrollLeft = 0
  subject.element.scrollWidth = 320
  subject.revealCurrent()
  assert.equal(subject.element.scrollLeft, 0)
  subject.element.scrollWidth = 1000
  subject.element.querySelector = () => null
  assert.doesNotThrow(() => subject.revealCurrent())
})

test("password visibility resets before a Turbo snapshot can retain readable credentials", () => {
  const subject = controller("password")
  const attributes = new Map()
  subject.inputTarget = { type: "password" }
  subject.showTarget = { hidden: false }
  subject.hideTarget = { hidden: true }
  subject.toggleTarget = { hidden: true, setAttribute: (key, value) => attributes.set(key, value) }
  subject.connect()
  subject.toggle()
  assert.equal(subject.inputTarget.type, "text")
  assert.equal(attributes.get("aria-pressed"), "true")
  subject.hide()
  assert.equal(subject.inputTarget.type, "password")
  assert.equal(attributes.get("aria-label"), "Показати пароль")
  assert.equal(subject.showTarget.hidden, false)
  assert.equal(subject.hideTarget.hidden, true)
  assert.equal(attributes.get("aria-pressed"), "false")
})

test("illustration dialog opens with focusable controls, supports original size and closes on backdrop", () => {
  const subject = controller("image_viewer")
  const classes = new Set()
  const attributes = new Map()
  subject.triggerTarget = { hidden: true }
  subject.imageTarget = { classList: {
    remove: value => classes.delete(value),
    toggle: value => { if (classes.has(value)) { classes.delete(value); return false } classes.add(value); return true }
  } }
  subject.zoomInTarget = { hidden: false }
  subject.zoomOutTarget = { hidden: true }
  subject.zoomTarget = { setAttribute: (key, value) => attributes.set(key, value) }
  subject.dialogTarget = { open: false, showModal() { this.open = true }, close() { this.open = false } }
  subject.connect()
  subject.open()
  assert.equal(subject.dialogTarget.open, true)
  subject.zoom()
  assert.equal(attributes.get("aria-pressed"), "true")
  subject.backdrop({ target: {} })
  assert.equal(subject.dialogTarget.open, true)
  subject.backdrop({ target: subject.dialogTarget })
  assert.equal(subject.dialogTarget.open, false)
  subject.open()
  assert.equal(classes.size, 0)
  subject.disconnect()
  assert.equal(subject.dialogTarget.open, false)
})
