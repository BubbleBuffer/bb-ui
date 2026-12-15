// Runs inside the page: reads what is painted from the DOM and computed
// styles, without knowing any component. Passed to page.evaluate.
export function extractPaint(options) {
  const round = (n) => Math.round(n * 10) / 10;
  const hex2 = (n) => Math.round(Math.max(0, Math.min(255, n))).toString(16).padStart(2, '0');
  /** "rgb(1, 2, 3)" / "rgba(1, 2, 3, 0.5)" / "color(srgb ...)" times `opacity`, as #rrggbbaa. */
  function color(css, opacity) {
    const m = /^rgba?\(([^)]*)\)$/.exec(css.trim());
    let r, g, b, a = 1;
    if (m) {
      const p = m[1].split(/[ ,/]+/).filter(Boolean).map(Number);
      [r, g, b] = p;
      if (p.length > 3) a = p[3];
    } else {
      const c = /^color\(srgb ([^)]*)\)$/.exec(css.trim());
      if (!c) return null;
      const p = c[1].split(/[ /]+/).map(Number);
      r = p[0] * 255; g = p[1] * 255; b = p[2] * 255;
      if (p.length > 3) a = p[3];
    }
    a *= opacity;
    if (a <= 0.0005) return null;
    return `#${hex2(r)}${hex2(g)}${hex2(b)}${hex2(a * 255)}`;
  }
  function opacityOf(el) {
    let o = 1;
    for (let e = el; e; e = e.parentElement) o *= Number(getComputedStyle(e).opacity);
    return o;
  }
  function splitTop(s) {
    const out = [];
    let depth = 0, cur = '';
    for (const ch of s) {
      if (ch === '(') depth++;
      if (ch === ')') depth--;
      if (ch === ',' && depth === 0) { out.push(cur.trim()); cur = ''; } else cur += ch;
    }
    if (cur.trim()) out.push(cur.trim());
    return out;
  }
  function shadows(css, opacity) {
    if (!css || css === 'none') return [];
    const list = [];
    for (const part of splitTop(css)) {
      if (/\binset\b/.test(part)) continue;
      const m = /^(rgba?\([^)]*\)|color\([^)]*\))\s+(-?[\d.]+)px\s+(-?[\d.]+)px\s+(-?[\d.]+)px(?:\s+(-?[\d.]+)px)?/.exec(part);
      if (!m) continue;
      const c = color(m[1], opacity);
      if (!c) continue;
      list.push({ color: c, x: Number(m[2]), y: Number(m[3]), blur: Number(m[4]), spread: Number(m[5] ?? 0) });
    }
    return list;
  }
  const px = (v) => Number.parseFloat(v) || 0;
  const rectOf = (r) => [round(r.left), round(r.top), round(r.width), round(r.height)];
  function visible(el, cs) {
    return cs.display !== 'none' && cs.visibility !== 'hidden';
  }
  function weightOf(cs) {
    const m = /"wght"\s+([\d.]+)/.exec(cs.fontVariationSettings || '');
    return m ? Number(m[1]) : Number(cs.fontWeight);
  }
  const mirror = document.createElement('span');
  mirror.style.cssText = 'position:fixed;left:0;top:0;visibility:hidden;white-space:pre';
  document.body.append(mirror);

  const paint = [];
  const skip = new Set(options.skip ?? []);

  function textEntry(el, rects, text, cs, opacity) {
    if (!rects.length || !text) return;
    const l = Math.min(...rects.map((r) => r.left));
    const t = Math.min(...rects.map((r) => r.top));
    const rr = Math.max(...rects.map((r) => r.right));
    const bb = Math.max(...rects.map((r) => r.bottom));
    const c = color(cs.color, opacity);
    if (!c) return;
    const size = px(cs.fontSize);
    const lh = cs.lineHeight === 'normal' ? size * 1.2 : px(cs.lineHeight);
    paint.push({
      kind: 'text',
      text,
      rect: [round(l), round(t), round(rr - l), round(bb - t)],
      color: c,
      family: cs.fontFamily.split(',')[0].trim().replace(/^["']|["']$/g, ''),
      size: round(size),
      weight: weightOf(cs),
      line: round(lh),
    });
  }

  function walk(el) {
    const cs = getComputedStyle(el);
    if (!visible(el, cs)) return;
    if (skip.has(el.id)) {
      for (const child of el.children) walk(child);
      return;
    }
    const opacity = opacityOf(el);
    if (opacity <= 0.0005) return;
    const rect = el.getBoundingClientRect();
    const isSvg = el instanceof SVGElement;
    if (el.matches('svg[data-icon]')) {
      const c = color(cs.color, opacity);
      if (c) paint.push({ kind: 'icon', name: el.getAttribute('data-icon'), rect: rectOf(rect), color: c, stroke: Number(el.getAttribute('data-stroke')) });
      return;
    }
    if (isSvg) return;
    if (rect.width > 0 && rect.height > 0) {
      const fill = color(cs.backgroundColor, opacity);
      const sides = ['Top', 'Right', 'Bottom', 'Left'].map((s) => {
        const w = px(cs[`border${s}Width`]);
        return cs[`border${s}Style`] === 'none' || w === 0 ? null : { width: w, color: color(cs[`border${s}Color`], opacity) };
      });
      const sh = shadows(cs.boxShadow, opacity);
      const hasBorder = sides.some((s) => s && s.color);
      if (fill || hasBorder || sh.length) {
        const box = { kind: 'box', rect: rectOf(rect) };
        if (fill) box.fill = fill;
        const radii = [cs.borderTopLeftRadius, cs.borderTopRightRadius, cs.borderBottomRightRadius, cs.borderBottomLeftRadius].map((r) =>
          round(Math.min(px(r), rect.height / 2, rect.width / 2)),
        );
        if (radii.some((r) => r > 0)) box.radius = radii;
        if (hasBorder) {
          const [t, r, b, l] = sides;
          const same = t && r && b && l && t.width === r.width && r.width === b.width && b.width === l.width && t.color === r.color && r.color === b.color && b.color === l.color;
          if (same) box.border = { width: t.width, color: t.color };
          else {
            box.borders = {};
            ['top', 'right', 'bottom', 'left'].forEach((n, i) => {
              if (sides[i] && sides[i].color) box.borders[n] = sides[i];
            });
          }
        }
        if (sh.length) box.shadow = sh;
        paint.push(box);
      }
      if (cs.outlineStyle !== 'none' && px(cs.outlineWidth) > 0) {
        const c = color(cs.outlineColor, opacity);
        if (c) {
          const w = px(cs.outlineWidth);
          const grow = px(cs.outlineOffset) + w / 2;
          const base = [cs.borderTopLeftRadius, cs.borderTopRightRadius, cs.borderBottomRightRadius, cs.borderBottomLeftRadius].map((r) =>
            Math.min(px(r), rect.height / 2, rect.width / 2),
          );
          paint.push({
            kind: 'ring',
            rect: [round(rect.left - grow), round(rect.top - grow), round(rect.width + 2 * grow), round(rect.height + 2 * grow)],
            width: w,
            color: c,
            radius: base.map((r) => round(r + grow)),
          });
        }
      }
    }
    if (el instanceof HTMLInputElement) {
      const value = el.type === 'password' ? '•'.repeat(el.value.length) : el.value;
      if (value) {
        mirror.style.font = cs.font;
        mirror.style.fontVariationSettings = cs.fontVariationSettings;
        mirror.style.letterSpacing = cs.letterSpacing;
        mirror.textContent = value;
        const m = mirror.getBoundingClientRect();
        const left = rect.left + px(cs.borderLeftWidth) + px(cs.paddingLeft);
        const top = rect.top + (rect.height - m.height) / 2;
        textEntry(el, [{ left, top, right: left + m.width, bottom: top + m.height }], value, cs, opacity);
      }
      return;
    }
    // Own text nodes of this element make one paragraph.
    const nodes = [...el.childNodes].filter((n) => n.nodeType === 3 && n.textContent.trim());
    if (nodes.length) {
      const rects = [];
      let text = '';
      for (const n of nodes) {
        const range = document.createRange();
        range.selectNodeContents(n);
        rects.push(...[...range.getClientRects()].filter((r) => r.width > 0));
        text += n.textContent;
      }
      textEntry(el, rects, text.replace(/\s+/g, ' ').trim(), cs, opacity);
    }
    for (const child of el.children) walk(child);
  }
  for (const child of document.body.children) {
    if (child !== mirror) walk(child);
  }
  mirror.remove();
  return paint;
}

/** Looks up a control by key or `label:Text`; returns its centre and rect. */
export function findControl(key) {
  const round = (n) => Math.round(n * 10) / 10;
  let el;
  if (key.startsWith('label:')) {
    const want = key.slice(6);
    el = [...document.querySelectorAll('button, input, [role]')].find(
      (e) => (e.getAttribute('aria-label') ?? e.textContent ?? '').trim() === want,
    );
  } else {
    el = document.getElementById(key) ?? document.querySelector(`[data-intent="${CSS.escape(key)}"]`);
  }
  if (!el) return null;
  const r = el.getBoundingClientRect();
  return { x: r.left + r.width / 2, y: r.top + r.height / 2, rect: [round(r.left), round(r.top), round(r.width), round(r.height)] };
}
