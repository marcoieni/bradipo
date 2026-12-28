/* The light and dark switch. It loads in <head>, without `defer`, so that it runs before the page first shows.
 *
 * It keeps `data-theme="light"` or `"dark"` on <html>: the system's until the visitor chooses. bradipo.css sets
 * `color-scheme` from it, which `light-dark(…, …)` follows. */

(() => {
  const root = document.documentElement;
  const system = matchMedia("(prefers-color-scheme: dark)");
  const key = "bradipo-theme";
  const systemTheme = () => (system.matches ? "dark" : "light");
  /** What the visitor chose, or null. */
  let chosen = null;
  try {
    chosen = localStorage.getItem(key);
  } catch {
    // Without storage, the choice lasts as long as the page.
  }

  function apply() {
    root.dataset.theme = chosen ?? systemTheme();
    document.querySelector(".theme")?.setAttribute("aria-pressed", String(root.dataset.theme === "dark"));
  }

  apply();
  system.addEventListener("change", apply);
  document.addEventListener("DOMContentLoaded", () => {
    apply();
    document.querySelector(".theme").addEventListener("click", () => {
      const theme = root.dataset.theme === "dark" ? "light" : "dark";
      // Back at the system's theme, the page follows the system again.
      chosen = theme === systemTheme() ? null : theme;
      try {
        if (chosen) localStorage.setItem(key, chosen);
        else localStorage.removeItem(key);
      } catch {}
      apply();
    });
  });
})();
