// What the web pages hold that packages/bb_web/parity/extract.mjs cannot see by
// itself. Both functions run inside the page.

/**
 * The paint of the page. Around the shared extractor: the stage is left out, a
 * cut-corner block (layers with clip paths) is read back as one box from the
 * computed styles of its layers, a spinner is left out (the Flutter recorder
 * does not see painted ones) and an empty field's placeholder is a text.
 */
export function paintOf(extractPaint) {
  const round = (n) => Math.round(n * 10) / 10;
  const hex = (css, opacity = 1) => {
    const p = /^rgba?\(([^)]*)\)$/.exec(css)?.[1].split(/[ ,/]+/).filter(Boolean).map(Number)
      ?? /^color\(srgb ([^)]*)\)$/.exec(css)?.[1].split(/[ /]+/).map((v, i) => (i < 3 ? v * 255 : Number(v)));
    if (!p) return null;
    const a = (p[3] ?? 1) * opacity;
    return a <= 0.0005 ? null : '#' + [p[0], p[1], p[2], a * 255].map((v) => Math.round(v).toString(16).padStart(2, '0')).join('');
  };
  const opacityOf = (e) => {
    let o = 1;
    for (; e; e = e.parentElement) o *= Number(getComputedStyle(e).opacity);
    return o;
  };
  const stage = [...document.querySelectorAll('#app *')].find((e) => getComputedStyle(e).display !== 'contents');
  stage.id = 'stage';

  const blocks = [], hidden = [];
  for (const holder of document.querySelectorAll('[data-block]')) {
    const layers = [...holder.children];
    const face = layers.at(-1), line = layers.length > 1 ? layers.at(-2) : null;
    const r = holder.getBoundingClientRect(), o = opacityOf(holder);
    // What is not shown, as in a closed menu, has no box.
    if (!holder.checkVisibility()) continue;
    const box = { kind: 'box', rect: [r.left, r.top, r.width, r.height].map(round) };
    const fill = hex(getComputedStyle(face).backgroundColor, o);
    if (fill) box.fill = fill;
    const inset = parseFloat(getComputedStyle(face).left) || 0;
    const radius = holder.dataset.block.split(',').map(Number);
    if (radius.some((v) => v > 0)) box.radius = radius;
    const edge = line && inset && hex(getComputedStyle(line).backgroundColor, o);
    if (edge) box.border = { width: round(inset), color: edge };
    if (fill || edge) blocks.push(box);
    hidden.push(holder);
  }
  // Nor are focus rings, which are painted too, nor what else Flutter paints as
  // paths; the screenshots hold them.
  hidden.push(...document.querySelectorAll('[data-spin], [data-ring], [data-paint], details:not([open]) > :not(summary)'));
  const was = hidden.map((e) => e.style.display);
  hidden.forEach((e) => (e.style.display = 'none'));
  // A span holding only the hidden layers must not move anything: all are absolute.
  const paint = extractPaint({ skip: ['stage'] });
  hidden.forEach((e, i) => (e.style.display = was[i]));
  // Words cut short with an ellipsis are as wide as what shows, as in Flutter.
  for (const e of document.querySelectorAll('#app *')) {
    if (getComputedStyle(e).textOverflow !== 'ellipsis' || e.scrollWidth <= e.clientWidth) continue;
    const r = e.getBoundingClientRect();
    for (const p of paint) {
      const [x, y, w, h] = p.rect;
      if (p.kind === 'text' && x >= r.left - 1 && y >= r.top - 2 && y + h <= r.bottom + 2 && x + w > r.right) p.rect = [x, y, round(r.right - x), h];
    }
  }

  for (const field of document.querySelectorAll('input[placeholder], textarea[placeholder]')) {
    if (field.value || !field.placeholder) continue;
    const cs = getComputedStyle(field), r = field.getBoundingClientRect();
    const color = hex(getComputedStyle(field, '::placeholder').color, opacityOf(field));
    if (!color) continue;
    const weight = Number(/"wght"\s+([\d.]+)/.exec(cs.fontVariationSettings)?.[1] ?? cs.fontWeight);
    const size = parseFloat(cs.fontSize), line = cs.lineHeight === 'normal' ? size * 1.2 : parseFloat(cs.lineHeight);
    const span = document.createElement('span');
    span.style.cssText = 'position:fixed;left:0;top:0;visibility:hidden;white-space:pre';
    // Not the `font` shorthand: it is empty when a longhand cannot be written in it.
    for (const key of ['fontFamily', 'fontSize', 'fontWeight', 'fontStyle', 'lineHeight', 'fontFeatureSettings']) span.style[key] = cs[key];
    span.style.fontVariationSettings = cs.fontVariationSettings;
    span.style.letterSpacing = cs.letterSpacing;
    span.textContent = field.placeholder;
    document.body.append(span);
    const m = span.getBoundingClientRect();
    span.remove();
    const spacing = parseFloat(cs.letterSpacing) || 0;
    paint.push({
      ...(spacing && { tracking: round(spacing) }),
      kind: 'text',
      text: field.placeholder,
      rect: [r.left + parseFloat(cs.paddingLeft), r.top + (line - m.height) / 2, m.width, m.height].map(round),
      color,
      family: cs.fontFamily.split(',')[0].trim().replace(/^["']|["']$/g, ''),
      size: round(size),
      weight,
      line: round(line),
    });
  }
  // A box cut by its own clip path says its corners.
  for (const cut of document.querySelectorAll('[data-cut]')) {
    const r = cut.getBoundingClientRect(), rect = String([r.left, r.top, r.width, r.height].map(round));
    const box = paint.find((p) => p.kind === 'box' && p.fill && String(p.rect) === rect);
    if (box) box.radius = cut.dataset.cut.split(',').map(Number);
  }
  // A block's shadow is a layer of its own under it; Flutter draws one box.
  for (const box of blocks) {
    const at = paint.findIndex((p) => p.kind === 'box' && p.shadow && !p.fill && !p.border && String(p.rect) === String(box.rect));
    if (at >= 0) box.shadow = paint.splice(at, 1)[0].shadow;
  }
  return [...blocks, ...paint];
}

/** A control's centre by its key, which a field has as `id` and others as
 * `data-id`, or by what it is called as `label:Text`. */
export function find(key) {
  const label = key.startsWith('label:') ? key.slice(6) : null;
  const el = label === null
    // The one that shows: a closed menu may hold the same names.
    ? document.getElementById(key) ?? [...document.querySelectorAll(`[data-id="${CSS.escape(key)}"]`)].find((e) => e.getClientRects().length)
    : [...document.querySelectorAll('button, a, summary, input, textarea, [role]')].find((e) => (e.getAttribute('aria-label') ?? e.textContent).trim() === label && e.getClientRects().length);
  if (!el) return null;
  const r = el.getBoundingClientRect();
  return { x: r.left + r.width / 2, y: r.top + r.height / 2 };
}
