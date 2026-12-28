// The close-up of the banner is a copy of the real one, with its controls out.
const closeUp = document.querySelector("body > .bradipo-banner").cloneNode(true);
closeUp.hidden = false;
closeUp.setAttribute("data-open", "");
closeUp.style.cssText = "--bradipo-left: .93";
closeUp.querySelector(".bradipo-phrase").textContent = "Walk around the room";
closeUp.querySelector("[data-do=snooze] span").textContent = "Snooze 2 min";
closeUp.querySelector(".bradipo-banner-time").textContent = "1:55";
document.querySelector(".close-up").prepend(closeUp);

document.querySelector(".callout").addEventListener("click", () => Bradipo.openMenu());

// As in Notes, Return goes from the title to the text.
document.querySelector("#title").addEventListener("beforeinput", (event) => {
  if (!["insertParagraph", "insertLineBreak"].includes(event.inputType)) return;
  event.preventDefault();
  const note = document.querySelector("#note");
  note.focus();
  note.setSelectionRange(0, 0);
});

// With the keyboard, the browser leaves a name that's partly under the columns that stay in place where it is. Only the table
// scrolls, and not for a mouse or a finger, whose click would miss the name.
document.querySelector(".comparison thead").addEventListener("focusin", ({ target }) => {
  if (target.matches(":focus-visible")) target.scrollIntoView({ container: "nearest", block: "nearest", inline: "nearest", behavior: "instant" });
});

for (const button of document.querySelectorAll("[data-copy]")) {
  const label = button.querySelector("span"), source = document.querySelector(button.dataset.copy);
  let reset;
  button.addEventListener("click", async () => {
    let isCopied = true;
    try {
      await navigator.clipboard.writeText(source.textContent);
    } catch {
      // Not every page may use the clipboard, such as one in a sandboxed frame. The selection stays, for ⌘C.
      getSelection().selectAllChildren(source);
      isCopied = document.execCommand("copy");
    }
    label.textContent = isCopied ? "Copied" : "Press ⌘C";
    Bradipo.say(label.textContent);
    clearTimeout(reset);
    reset = setTimeout(() => { label.textContent = "Copy"; }, 2000);
  });
}
