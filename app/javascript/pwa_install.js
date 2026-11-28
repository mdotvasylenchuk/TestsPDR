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
document.addEventListener("turbo:load", updateInstallControls)
