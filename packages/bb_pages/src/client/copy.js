// The Copy button of code blocks. Without a script the button stays hidden.
for (const button of document.querySelectorAll('.bbp-copy')) {
  button.hidden = false;
  let timer;
  button.addEventListener('click', async () => {
    const code = button.closest('.bbp-code').querySelector('code');
    try {
      await navigator.clipboard.writeText(code.textContent);
      button.textContent = 'Copied';
    } catch {
      // No clipboard here, such as on plain http: select it for the keyboard.
      getSelection().selectAllChildren(code);
      button.textContent = 'Selected';
    }
    clearTimeout(timer);
    timer = setTimeout(() => { button.textContent = 'Copy'; }, 2000);
  });
}
