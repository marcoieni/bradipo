const desktop = document.querySelector(".mac-screen");
const switcher = document.querySelector(".mac-toggle");
switcher.hidden = false;
switcher.addEventListener("click", event => {
  const button = event.target.closest("button");
  if (!button) return;
  const mode = button.dataset.mode;
  desktop.dataset.mode = mode;
  desktop.querySelector(".mac-break-card").hidden = mode === "work";
  desktop.querySelector(".mac-popover").hidden = mode === "break";
  for (const option of switcher.querySelectorAll("button")) {
    option.setAttribute("aria-pressed", String(option === button));
  }
});
