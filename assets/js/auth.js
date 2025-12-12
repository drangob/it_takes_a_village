// Auth completion for non-LiveView pages (used by auth_complete.html.heex)
const initAuthComplete = async () => {
  const el = document.getElementById("auth-complete")
  if (!el) return

  const redirectPath = el.dataset.redirectPath

  // Wait for Clerk to be fully loaded
  if (!window.Clerk) {
    await new Promise(resolve => {
      const check = setInterval(() => {
        if (window.Clerk) {
          clearInterval(check)
          resolve()
        }
      }, 100)
    })
  }

  await window.Clerk.load()

  // Wait for the session to be available (cookie set)
  if (!window.Clerk.session) {
    await new Promise(resolve => {
      window.Clerk.addListener(({ session }) => {
        if (session) resolve()
      })
    })
  }

  window.location.href = redirectPath
}

// Run on DOMContentLoaded for regular pages
document.addEventListener("DOMContentLoaded", initAuthComplete)

