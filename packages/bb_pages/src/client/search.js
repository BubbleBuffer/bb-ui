// Searches the titles and the text of the wiki. The index loads on first use.
(() => {
  const box = document.querySelector('.bbp-search');
  if (!box) return;
  const input = box.querySelector('input');
  const status = box.querySelector('[role=status]');
  const list = box.querySelector('ul');
  const indexUrl = new URL(box.dataset.index, location.href);
  const root = new URL('../', indexUrl);
  let loading;
  box.hidden = false;

  // A long tree starts at the page shown.
  const tree = document.querySelector('.bbp-tree');
  const here = tree.querySelector('[aria-current]');
  if (here) tree.scrollTop = here.getBoundingClientRect().top - tree.getBoundingClientRect().top - tree.clientHeight / 2;

  const load = () => {
    loading ??= new Promise((resolve, reject) => {
      const script = document.createElement('script');
      script.src = indexUrl;
      script.onload = () => resolve(window.bbPagesIndex.map((page) => ({
        ...page, lowTitle: page.title.toLowerCase(), lowText: page.text.toLowerCase(),
      })));
      script.onerror = () => { loading = undefined; reject(new Error('no index')); };
      document.head.append(script);
    });
    return loading;
  };

  function score(page, words) {
    let sum = 0;
    for (const word of words) {
      const at = page.lowTitle.indexOf(word);
      if (at === 0) sum += 12;
      else if (at > 0) sum += 8;
      else if (page.lowText.includes(word)) sum += 1;
      else return 0;
    }
    return sum;
  }

  /** The text around the first word found, with every word marked. */
  function snippet(page, words) {
    const found = words.map((word) => page.lowText.indexOf(word)).filter((at) => at >= 0);
    if (!found.length) return null;
    const from = Math.max(0, page.text.lastIndexOf(' ', Math.max(0, Math.min(...found) - 30)) + 1);
    const end = from + 110 < page.text.length ? page.text.lastIndexOf(' ', from + 110) : page.text.length;
    const text = page.text.slice(from, end > from ? end : from + 110) + (end < page.text.length ? '…' : '');
    const low = text.toLowerCase();
    const line = document.createElement('small');
    let at = 0;
    while (at < text.length) {
      let next = text.length;
      let size = 0;
      for (const word of words) {
        const hit = low.indexOf(word, at);
        if (hit >= 0 && hit < next) { next = hit; size = word.length; }
      }
      line.append(text.slice(at, next));
      if (size) {
        const mark = document.createElement('mark');
        mark.textContent = text.slice(next, next + size);
        line.append(mark);
      }
      at = next + size;
    }
    return line;
  }

  let turn = 0;
  async function search() {
    const mine = ++turn;
    const words = input.value.toLowerCase().split(/\s+/).filter(Boolean);
    box.toggleAttribute('data-active', words.length > 0);
    if (!words.length) {
      list.replaceChildren();
      status.textContent = '';
      return;
    }
    let pages;
    try {
      pages = await load();
    } catch {
      status.textContent = 'Search is not available';
      return;
    }
    if (mine !== turn) return;
    const results = pages.map((page) => ({ page, points: score(page, words) }))
      .filter(({ points }) => points).sort((a, b) => b.points - a.points);
    status.textContent = results.length === 1 ? '1 page' : `${results.length} pages`;
    list.replaceChildren(...results.slice(0, 20).map(({ page }) => {
      const item = document.createElement('li');
      const link = document.createElement('a');
      link.href = new URL(page.url, root);
      const title = document.createElement('b');
      title.textContent = page.title;
      link.append(title);
      if (page.in) {
        const where = document.createElement('small');
        where.textContent = page.in;
        link.append(where);
      }
      const text = snippet(page, words);
      if (text) link.append(text);
      item.append(link);
      return item;
    }));
  }

  input.addEventListener('focus', () => load().catch(() => {}), { once: true });
  input.addEventListener('input', search);
  box.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && input.value) {
      input.value = '';
      input.focus();
      search();
    }
  });
  if (input.value) search();
})();
