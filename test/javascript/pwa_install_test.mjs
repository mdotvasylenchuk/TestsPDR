import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

function fixture({ standalone = false } = {}) {
  const listeners = new Map()
  const button = { hidden: true, disabled: false, onclick: null }
  const help = { hidden: false }
  const document = {
    querySelector: () => null,
    addEventListener: (name, handler) => listeners.set(name, handler),
    querySelectorAll: selector => selector === "[data-pwa-install]" ? [help] : [button]
  }
  const window = {
    addEventListener: (name, handler) => listeners.set(name, handler),
    matchMedia: () => ({ matches: standalone })
  }
  vm.runInNewContext(readFileSync(new URL("../../app/javascript/pwa_install.js", import.meta.url), "utf8"), {
    window, document, navigator: { standalone }
  })
  return { button, help, fire: (name, event) => listeners.get(name)?.(event) }
}

test("install button becomes available only after a browser prompt and survives Turbo visits", async () => {
  const f = fixture()
  f.fire("turbo:load")
  assert.equal(f.button.hidden, true)
  assert.equal(f.help.hidden, false)
  let prompted = 0
  let prevented = false
  f.fire("beforeinstallprompt", {
    preventDefault() { prevented = true },
    async prompt() { prompted++ },
    userChoice: Promise.resolve({ outcome: "dismissed" })
  })
  assert.equal(prevented, true)
  assert.equal(f.button.hidden, false)
  f.fire("turbo:load")
  await f.button.onclick()
  assert.equal(prompted, 1)
  assert.equal(f.button.hidden, true)
  f.fire("turbo:load")
  assert.equal(f.button.hidden, true)
  assert.equal(f.help.hidden, false)
})

test("installed apps hide installation help on subsequent Turbo visits", () => {
  const f = fixture()
  f.fire("appinstalled")
  f.fire("turbo:load")
  assert.equal(f.help.hidden, true)
  assert.equal(f.button.hidden, true)
})

test("standalone apps do not show install help", () => {
  const f = fixture({ standalone: true })
  f.fire("turbo:load")
  assert.equal(f.help.hidden, true)
})

test("failed browser prompts leave manual help and can be replaced with a new prompt", async () => {
  const f = fixture()
  f.fire("beforeinstallprompt", {
    preventDefault() {},
    async prompt() { throw new Error("Browser declined") }
  })
  await f.button.onclick()
  assert.equal(f.button.hidden, true)
  assert.equal(f.help.hidden, false)
  f.fire("beforeinstallprompt", {
    preventDefault() {},
    async prompt() {},
    userChoice: Promise.resolve({ outcome: "accepted" })
  })
  await f.button.onclick()
  assert.equal(f.help.hidden, true)
})
