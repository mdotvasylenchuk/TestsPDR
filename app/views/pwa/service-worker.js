const CACHE = "pdr-offline-v1"

self.addEventListener("install", event => event.waitUntil(self.skipWaiting()))
self.addEventListener("activate", event => event.waitUntil(self.clients.claim()))

async function navigate(request, url) {
  const pack = await caches.match("/offline", { cacheName: CACHE }).catch(() => null)
  if (!pack) return fetch(request)
  if (url.pathname === "/offline") return pack

  // A sleeping host can return its own loading page with HTTP 200.
  const network = fetch(request).then(response => {
    if (response.type === "opaqueredirect" || response.redirected) return response
    return response.ok && response.headers.has("X-PDR-Ready") ? response : pack
  }).catch(() => pack)
  if (url.searchParams.has("online")) return network
  return Promise.race([network, new Promise(resolve => setTimeout(() => resolve(pack), 1000))])
}

self.addEventListener("fetch", event => {
  const request = event.request
  if (request.method !== "GET" || request.mode !== "navigate") return
  const url = new URL(request.url)
  if (url.origin === self.location.origin && ["/", "/sections", "/offline"].includes(url.pathname)) {
    event.respondWith(navigate(request, url))
  }
})
