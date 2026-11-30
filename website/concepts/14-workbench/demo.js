const intervals = {
  work: { digits: "2000", label: "Work interval, 20 minutes" },
  short: { digits: "0200", label: "Short break, 2 minutes" },
  long: { digits: "0500", label: "Long break, 5 minutes" }
};
const keys = document.querySelector(".bench-controls");
const lcd = document.querySelector(".bench-lcd");
keys.hidden = false;
keys.addEventListener("click", event => {
  const button = event.target.closest("button");
  if (!button) return;
  const mode = button.dataset.mode;
  const interval = intervals[mode];
  lcd.querySelectorAll(".bench-digit").forEach((digit, index) => {
    digit.dataset.digit = interval.digits[index];
  });
  lcd.querySelector(".bench-lcd-mode").textContent = mode.toUpperCase();
  lcd.setAttribute("aria-label", interval.label);
  for (const key of keys.querySelectorAll("button")) {
    key.setAttribute("aria-pressed", String(key === button));
  }
});
