import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const worker = readFileSync(new URL("../../app/views/pwa/service-worker.js", import.meta.url), "utf8")
const pack = new Response("offline")
const home = new Response("online", { headers: { "X-PDR-Ready": "1" } })

function navigate(fetch, { path = "/", method = "GET", mode = "navigate", saved = pack } = {}) {
  const listeners = {}
  const origin = "https://example.test"
  vm.runInNewContext(worker, {
    URL, fetch,
    self: { location: { origin }, addEventListener: (key, callback) => listeners[key] = callback },
    caches: { match: async key => key === "/offline" ? saved : null },
    setTimeout: callback => setImmediate(callback)
  })
  let response
  listeners.fetch({ request: { url: origin + path, method, mode }, respondWith: result => response = result })
  return response
}

test("launch prefers a ready application and preserves redirects", async () => {
  assert.equal(await navigate(async () => home), home)
  const redirect = { type: "opaqueredirect" }
  assert.equal(await navigate(async () => redirect), redirect)
  assert.equal(await navigate(async () => home, { saved: null }), home)
})

test("offline pack replaces stalled, failed and hosting splash responses", async () => {
  assert.equal(await navigate(() => new Promise(() => {})), pack)
  assert.equal(await navigate(async () => { throw new Error("offline") }), pack)
  assert.equal(await navigate(async () => new Response("loading")), pack)
  assert.equal(await navigate(async () => new Response("", { status: 503 })), pack)
})

test("explicit offline visits avoid the network and online answers bypass the worker", async () => {
  let calls = 0
  const fetch = async () => { calls++; return home }
  assert.equal(await navigate(fetch, { path: "/offline" }), pack)
  assert.equal(navigate(fetch, { method: "POST" }), undefined)
  assert.equal(navigate(fetch, { path: "/exams/12" }), undefined)
  assert.equal(navigate(fetch, { mode: "cors" }), undefined)
  assert.equal(calls, 0)
})
