import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

// Run the real controller methods with lightweight Stimulus/DOM and clock stand-ins.
function loadController(name, overrides = {}) {
  const source = readFileSync(new URL(`../../app/javascript/controllers/${name}_controller.js`, import.meta.url), "utf8")
    .replace(/^import[^\n]*\n/, "")
    .replace("export default class", "ControllerUnderTest = class")
  const context = vm.createContext({ Controller: class {}, ControllerUnderTest: null, ...overrides })
  vm.runInContext(source, context)
  return new context.ControllerUnderTest()
}

function timerFixture({ serverNow, browserNow, deadline }) {
  let now = browserNow
  let submitted = 0
  let interval = null
  const classes = new Set()
  const controller = loadController("exam_timer", {
    Date: { parse: Date.parse, now: () => now },
    setInterval: callback => { interval = callback; return 1 },
    clearInterval: () => { interval = null }
  })
  controller.serverNowValue = new Date(serverNow).toISOString()
  controller.expiresAtValue = new Date(deadline).toISOString()
  controller.displayTarget = { textContent: "", classList: {
    toggle: (name, enabled) => enabled ? classes.add(name) : classes.delete(name)
  } }
  controller.formTarget = { requestSubmit: () => submitted++ }
  return { controller, classes, advance: ms => { now += ms; controller.tick() },
    submissions: () => submitted, interval: () => interval }
}

test("timer compensates for the browser clock and counts down to the saved deadline", () => {
  const start = Date.parse("2026-11-25T22:00:00Z")
  const fixture = timerFixture({ serverNow: start, browserNow: start + 300_000, deadline: start + 1_200_000 })
  fixture.controller.connect()
  assert.equal(fixture.controller.displayTarget.textContent, "20:00")
  fixture.advance(1000)
  assert.equal(fixture.controller.displayTarget.textContent, "19:59")
  fixture.advance(1_139_000)
  assert.equal(fixture.controller.displayTarget.textContent, "01:00")
  assert(fixture.classes.has("exam-timer-warning"))
  assert.equal(fixture.submissions(), 0)
  fixture.controller.disconnect()
  assert.equal(fixture.interval(), null)
})

test("timer resumed after reload preserves remaining time and submits expiry once", () => {
  const start = Date.parse("2026-11-25T22:00:00Z")
  const fixture = timerFixture({ serverNow: start + 180_000, browserNow: start + 180_000, deadline: start + 1_200_000 })
  fixture.controller.connect()
  assert.equal(fixture.controller.displayTarget.textContent, "17:00")
  fixture.advance(1_020_000)
  fixture.advance(1000)
  assert.equal(fixture.controller.displayTarget.textContent, "00:00")
  assert.equal(fixture.submissions(), 1)
  assert.equal(fixture.interval(), null)
})

test("answer selection auto-submits only in exam mode and requires a selected option", () => {
  const controller = loadController("answer")
  const classes = new Set()
  let submitted = 0
  controller.autoSubmitValue = true
  controller.optionTargets = [{ checked: false }]
  controller.submitTarget = { disabled: false, classList: { add: value => classes.add(value) } }
  controller.element = { requestSubmit: submitter => { assert.equal(submitter, controller.submitTarget); submitted++ } }
  controller.connect()
  controller.choose()
  assert.equal(submitted, 0)
  assert(classes.has("hidden"))
  controller.optionTargets[0].checked = true
  controller.choose()
  assert.equal(submitted, 1)
  controller.autoSubmitValue = false
  controller.choose()
  assert.equal(submitted, 1)
})


function exitFixture({ fresh = false, active = true, beaconAccepted = true } = {}) {
  const beacons = []
  const requests = []
  const redirects = []
  const location = { pathname: "/exams/7", replace: url => redirects.push(url) }
  const controller = loadController("exam_exit", {
    navigator: {
      sendBeacon: (url, body) => {
        beacons.push([url, body.get("authenticity_token")])
        return beaconAccepted
      }
    },
    fetch: (url, options) => {
      requests.push([url, options])
      return Promise.resolve()
    },
    window: { location },
    URLSearchParams
  })
  const values = {
    idValue: "7", freshValue: fresh, abandonUrlValue: "/exams/7/abandon",
    homeUrlValue: "/sections?category=B", examUrlValue: "/exams/7", csrfTokenValue: "token"
  }
  if (active) {
    const initial = new controller.constructor()
    Object.assign(initial, values, { freshValue: true })
    initial.connect()
  }
  Object.assign(controller, values)

  function nextController() {
    return Object.assign(new controller.constructor(), values, { freshValue: false })
  }
  return { controller, nextController, beacons, requests, redirects, location }
}

function renderEvent(examId) {
  return { detail: { newBody: {
    querySelector: () => examId ? { dataset: { examId } } : null
  } } }
}

test("starting an exam claims the document and changing questions does not abandon it", () => {
  const fixture = exitFixture({ fresh: true, active: false })
  fixture.controller.connect()
  fixture.controller.beforeRender(renderEvent("7"))
  assert.equal(fixture.beacons.length, 0)

  const next = fixture.nextController()
  next.connect()
  assert.equal(fixture.redirects.length, 0)
  assert.equal(fixture.beacons.length, 0)
})

test("browser Back abandons immediately and returning via history cannot restore it", () => {
  const fixture = exitFixture()
  fixture.controller.connect()
  fixture.location.pathname = "/sections"
  fixture.controller.back()
  fixture.controller.beforeRender(renderEvent(null))
  assert.deepEqual(fixture.beacons, [["/exams/7/abandon", "token"]])
  fixture.nextController().connect()
  assert.deepEqual(fixture.redirects, ["/sections?category=B"])

  fixture.controller.restore({ persisted: true })
  assert.deepEqual(fixture.redirects, ["/sections?category=B", "/sections?category=B"])
})

test("leaving or closing the document sends abandonment even when the beacon needs a fallback", () => {
  const fixture = exitFixture({ beaconAccepted: false })
  fixture.controller.connect()
  fixture.controller.leave()
  fixture.controller.leave()
  assert.equal(fixture.beacons.length, 1)
  assert.equal(fixture.requests.length, 1)
  assert.equal(fixture.requests[0][1].keepalive, true)
})

test("an exam URL reopened in a new tab or reloaded cannot resume", () => {
  const fixture = exitFixture({ active: false })
  fixture.controller.connect()
  assert.deepEqual(fixture.redirects, ["/sections?category=B"])
  assert.equal(fixture.beacons.length, 1)
})

test("the native leave warning does not discard progress when the user stays", () => {
  const fixture = exitFixture()
  fixture.controller.connect()
  let prevented = false
  const event = { preventDefault: () => { prevented = true }, returnValue: null }
  fixture.controller.confirmUnload(event)
  assert.equal(prevented, true)
  assert.equal(event.returnValue, "")
  assert.equal(fixture.beacons.length, 0)
  fixture.controller.beforeRender(renderEvent("7"))
  assert.equal(fixture.beacons.length, 0)
})
