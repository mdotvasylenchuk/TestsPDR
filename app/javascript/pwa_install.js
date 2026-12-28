// Keep the one-use browser prompt across Turbo page visits.
let installPrompt = null
let installed = false

function updateInstallControls() {
  const standalone = installed || window.matchMedia("(display-mode: standalone)").matches || navigator.standalone
  document.querySelectorAll("[data-pwa-install]").forEach(element => { element.hidden = !!standalone })
  document.querySelectorAll("[data-pwa-install-button]").forEach(button => {
    button.hidden = !!standalone || !installPrompt
    button.onclick = async () => {
      const prompt = installPrompt
      if (!prompt) return
      installPrompt = null
      updateInstallControls()
      try {
        await prompt.prompt()
        const choice = await prompt.userChoice
        if (choice.outcome === "accepted") installed = true
      } catch {
        // Manual installation instructions remain available if the browser declines.
      } finally {
        updateInstallControls()
      }
    }
  })
}

window.addEventListener("beforeinstallprompt", event => {
  event.preventDefault()
  installPrompt = event
  updateInstallControls()
})
window.addEventListener("appinstalled", () => {
  installed = true
  installPrompt = null
  updateInstallControls()
})

// Store only the self-contained training page. Replace it after the entire download succeeds.
async function prepareOffline(panel) {
  const link = panel.querySelector("a")
  const status = panel.querySelector("span")
  const { category, offlineVersion } = panel.dataset
  link.hidden = true
  status.textContent = "Завантажуємо питання для офлайн-тренування…"
  try {
    await navigator.serviceWorker.register("/service-worker", { updateViaCache: "none" })
    await navigator.serviceWorker.ready
    const cache = await caches.open("pdr-offline-v1")
    const saved = await cache.match("/offline")
    if (saved?.headers.get("X-PDR-Pack") !== offlineVersion) {
      const response = await fetch("/offline?category=" + encodeURIComponent(category), { cache: "no-store", redirect: "error" })
      if (response.status !== 200 || response.headers.get("X-PDR-Pack") !== offlineVersion) throw new Error("Invalid pack")
      const html = await response.blob()
      if (!panel.isConnected) return
      await cache.put("/offline", new Response(html, { headers: {
        "Content-Type": "text/html; charset=utf-8", "X-PDR-Pack": offlineVersion
      } }))
    }
    link.hidden = false
    status.textContent = "Готово для категорії " + category + " · Прогрес офлайн не зберігається"
  } catch {
    status.textContent = "Офлайн-набір недоступний. Перевір з’єднання та вільне місце й онови сторінку."
  }
}

document.addEventListener("turbo:load", () => {
  updateInstallControls()
  const panel = document.querySelector("[data-offline-version]")
  if (panel && navigator.serviceWorker) prepareOffline(panel)
})
