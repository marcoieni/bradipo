// The command is selectable even when clipboard access is unavailable in a local preview.
const copyCommand = document.querySelector('[data-copy-install]');
if (copyCommand) {
  const command = document.querySelector('.install-command code');
  copyCommand.hidden = false;
  copyCommand.addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(command.textContent);
      copyCommand.textContent = 'Copied';
    } catch {
      const selection = window.getSelection();
      const range = document.createRange();
      range.selectNodeContents(command);
      selection.removeAllRanges();
      selection.addRange(range);
      copyCommand.textContent = 'Selected';
    }
  });
}
