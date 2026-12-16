// Compares a recording of the web kit (build/parity) with the Flutter
// reference (../../parity/reference) under parity/tolerance.json.
//   node parity/compare.mjs [--only Component] [--reference dir] [--recording dir] [--tolerance file]
// Prints one line per difference and writes report.html next to the recording.
// Exit code 1 when there is a difference.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { PNG } from 'pngjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');
const args = process.argv.slice(2);
const option = (name) => {
  const i = args.indexOf(name);
  return i >= 0 ? args[i + 1] : undefined;
};
const only = option('--only');
const ignoreStroke = args.includes('--ignore-stroke');
const referenceDir = path.resolve(option('--reference') ?? path.join(root, '../../parity/reference'));
const recordingDir = path.resolve(option('--recording') ?? path.join(root, 'build/parity'));
const toleranceFile = option('--tolerance') ?? path.join(root, '../../parity/tolerance.json');
const tol = JSON.parse(fs.readFileSync(toleranceFile, 'utf8'));

const tokens = fs.existsSync(path.join(referenceDir, 'tokens.json')) ? JSON.parse(fs.readFileSync(path.join(referenceDir, 'tokens.json'), 'utf8')) : null;
/** The colour role names a hex has in a theme. */
function roleNames(theme, hex) {
  const colors = tokens?.themes?.[theme]?.colors ?? {};
  const names = Object.entries(colors).filter(([, v]) => v === hex).map(([k]) => k);
  return names.length ? ` (${names.join('/')})` : '';
}

const diffs = [];
const failingFrames = [];

const fmt = (v) => (typeof v === 'object' ? JSON.stringify(v) : String(v));

function rectTol(size, kind) {
  const t = tol[kind] ?? tol.rect;
  return Math.max(t.abs, t.rel * size);
}

function sameRect(a, b, kind = 'rect') {
  return a.every((v, i) => Math.abs(v - b[i]) <= rectTol(i < 2 ? Math.max(a[2], a[3]) : v, kind));
}

function compareFrame(ctx, ref, got, report) {
  const add = (what, expected, actual, note = '') =>
    report.push(`${ctx} ${what}: expected ${fmt(expected)}, got ${fmt(actual)}${note}`);
  const exact = (what, e, g, note = '') => {
    if (fmt(e) !== fmt(g)) add(what, e, g, note);
  };
  exact('log', ref.log, got.log);

  // A missing `enabled` means true and a missing `focused` means false (Flutter leaves them out on non-controls).
  // Flutter joins merged child texts with a newline, Chromium with a space.
  // Flutter records a tab as a selected button in a mutually exclusive group; the web markup keeps role="tab".
  // Flutter records a label-only Semantics container (TabStrip's tablist, ResizeHandle) as text; the web markup keeps role="tablist"/"separator".
  const normaliseRole = (role) => (role === 'tab' ? 'button' : role === 'tablist' || role === 'separator' ? 'text' : role);
  const norm = (e) => ({
    ...e,
    _role: e.role,
    role: normaliseRole(e.role),
    label: e.label?.replaceAll('\n', ' '),
    enabled: e.enabled ?? true,
    focused: e.focused ?? false,
  });
  // The web route is a labelled role="dialog"; Flutter records no node for a route, so it is left out here, not removed from the markup.
  let gotRaw = got.semantics.filter((e) => e.role !== 'dialog');
  // Flutter merges the neighbouring texts of a panel into one node labelled with them, newline apart, and boxes it as the whole panel.
  // The web keeps them as separate texts (merging them would flatten the dialog for screen readers). A reference label with newlines is
  // therefore matched against consecutive web texts; the pair counts as one node, with the web union box, or the reference box when
  // that contains the union (the panel).
  for (const r of ref.semantics) {
    const parts = r.role === 'text' && r.label?.includes('\n') ? r.label.split('\n') : null;
    const at = parts ? gotRaw.findIndex((_, i) => parts.every((p, k) => gotRaw[i + k]?.role === 'text' && gotRaw[i + k].label === p)) : -1;
    if (at < 0) continue;
    const run = gotRaw.slice(at, at + parts.length);
    const x0 = Math.min(...run.map((e) => e.rect[0])), y0 = Math.min(...run.map((e) => e.rect[1]));
    const x1 = Math.max(...run.map((e) => e.rect[0] + e.rect[2])), y1 = Math.max(...run.map((e) => e.rect[1] + e.rect[3]));
    const [rx, ry, rw, rh] = r.rect;
    const inside = rx <= x0 + 1 && ry <= y0 + 1 && rx + rw >= x1 - 1 && ry + rh >= y1 - 1;
    gotRaw = [...gotRaw.slice(0, at), { ...run[0], label: r.label, rect: inside ? r.rect : [x0, y0, x1 - x0, y1 - y0] }, ...gotRaw.slice(at + parts.length)];
  }
  const refSem = ref.semantics.map(norm);
  const gotSem = gotRaw.map(norm);
  const describe = (list) => list.map((s) => `${s.role}:${s.label ?? s.id ?? ''}`).join(',');
  // Nodes are paired by role, id and label first (in order, each used once); then what is left is a difference.
  const keyOf = (e) => `${e.role}|${e.id ?? ''}|${e.label ?? ''}`;
  const pool = new Map();
  gotSem.forEach((g, i) => pool.set(keyOf(g), [...(pool.get(keyOf(g)) ?? []), i]));
  const pairs = refSem.map((r) => {
    const list = pool.get(keyOf(r));
    return list?.length ? list.shift() : -1;
  });
  const usedGot = new Set(pairs.filter((i) => i >= 0));
  refSem.forEach((r, i) => {
    const at = `semantics ${r.role}${r.label ? ` "${r.label}"` : ''}${r.id ? ` #${r.id}` : ''}`;
    if (pairs[i] < 0) {
      // Same node with another label or id: report field by field against the nearest unpaired node of the same role.
      const near = gotSem.map((g, j) => [g, j]).filter(([g, j]) => !usedGot.has(j) && g.role === r.role).sort((x, y) => Math.hypot(x[0].rect[0] - r.rect[0], x[0].rect[1] - r.rect[1]) - Math.hypot(y[0].rect[0] - r.rect[0], y[0].rect[1] - r.rect[1]))[0];
      if (!near) return add(`${at}`, 'present', 'missing');
      usedGot.add(near[1]);
      pairs[i] = near[1];
    }
    const g = gotSem[pairs[i]];
    for (const key of ['role', 'id', 'label', 'value', 'obscured', 'selected', 'enabled', 'focused']) {
      // Flutter's TabStrip excludes the semantics of the focusable child, so its tab nodes do not report focus; the web tab does.
      if (key === 'focused' && g._role === 'tab') continue;
      exact(`${at} ${key}`, r[key], g[key]);
    }
    // Flutter boxes a panel's merged text as the whole panel; a web text inside that box is the same text.
    const holds = r.role === 'text' && r.rect[0] <= g.rect[0] + 1 && r.rect[1] <= g.rect[1] + 1 && r.rect[0] + r.rect[2] >= g.rect[0] + g.rect[2] - 1 && r.rect[1] + r.rect[3] >= g.rect[1] + g.rect[3] - 1;
    if (!holds && !sameRect(r.rect, g.rect)) add(`${at} rect`, r.rect, g.rect);
  });
  gotSem.forEach((g, j) => {
    if (!usedGot.has(j)) add(`semantics ${g.role} "${g.label ?? ''}"`, 'absent', 'present');
  });
  // Reading order: the focusable nodes (buttons and text boxes) follow each other in the same order.
  const focusable = (list, map) => list.map((e, i) => [e, i]).filter(([e]) => e.role === 'button' || e.role === 'textbox').map(([e]) => keyOf(e));
  const refOrder = focusable(refSem).join(' > ');
  const gotOrder = focusable(gotSem).join(' > ');
  if (refOrder !== gotOrder && refSem.length === gotSem.length) add('focus order', refOrder, gotOrder);

  // Paint entries are matched by kind and text or icon name, then by the nearest rectangle.
  const used = new Set();
  const centre = (r) => [r[0] + r[2] / 2, r[1] + r[3] / 2];
  // Two Ico names that share one glyph in the Lucide set are the same icon.
  const iconName = (n) => (n === 'copy' ? 'duplicate' : n);
  for (const r of ref.paint) {
    let best = -1;
    let bestD = Infinity;
    got.paint.forEach((g, i) => {
      if (used.has(i) || g.kind !== r.kind) return;
      const [a, b] = centre(r.rect);
      const [c, d] = centre(g.rect);
      const other = (r.kind === 'text' && r.text !== g.text) || (r.kind === 'icon' && iconName(r.name) !== iconName(g.name));
      const dist = Math.hypot(a - c, b - d) + Math.hypot(r.rect[2] - g.rect[2], r.rect[3] - g.rect[3]) + (other ? 10000 : 0);
      if (dist < bestD) [best, bestD] = [i, dist];
    });
    const at = `paint ${r.kind}${r.text ? ` "${r.text}"` : ''}${r.name ? ` ${r.name}` : ''} @${r.rect.map(Math.round)}`;
    if (best < 0) {
      add(`${at}`, 'present', 'missing');
      continue;
    }
    used.add(best);
    const g = got.paint[best];
    // Flutter records an input's text in the editor's own coordinates (origin 0,0), not the stage's: only a text that starts at the stage origin, where the web one does not, skips the rectangle.
    const localSpace = r.kind === 'text' && r.rect[0] < 2 && r.rect[1] < 2 && (g.rect[0] > 10 || g.rect[1] > 10);
    if (!localSpace && !sameRect(r.rect, g.rect, r.kind === 'text' ? 'textRect' : 'rect')) add(`${at} rect`, r.rect, g.rect);
    for (const key of ['fill', 'color']) {
      if (r[key] !== undefined || g[key] !== undefined) exact(`${at} ${key}`, r[key], g[key], r[key] ? roleNames(ref.theme, r[key]) : '');
    }
    if (r.kind === 'icon' && iconName(r.name) === iconName(g.name)) g.name = r.name;
    for (const key of ['text', 'family', 'size', 'weight', 'line', 'name', ...(ignoreStroke ? [] : ['stroke']), 'width']) {
      if (r[key] !== undefined || g[key] !== undefined) exact(`${at} ${key}`, r[key], g[key]);
    }
    if (r.radius || g.radius) {
      // Flutter records a pill's Radii.pill as 999; CSS clamps a corner radius to half the box.
      const clamp = (radius, rect) => radius.map((v) => Math.min(v, rect[2] / 2, rect[3] / 2));
      const rr = clamp(r.radius ?? [0, 0, 0, 0], r.rect);
      const gr = clamp(g.radius ?? [0, 0, 0, 0], g.rect);
      if (!rr.every((v, i) => Math.abs(v - gr[i]) <= tol.radius)) add(`${at} radius`, rr, gr);
    }
    for (const key of ['border', 'borders']) {
      if (r[key] || g[key]) exact(`${at} ${key}`, r[key], g[key], r[key]?.color ? roleNames(ref.theme, r[key].color) : '');
    }
    if (r.shadow || g.shadow) {
      const rs = r.shadow ?? [];
      const gs = g.shadow ?? [];
      if (rs.length !== gs.length) add(`${at} shadow count`, rs.length, gs.length);
      else {
        rs.forEach((s, i) => {
          const t = gs[i];
          const close = Math.abs(s.x - t.x) <= tol.shadow.offset && Math.abs(s.y - t.y) <= tol.shadow.offset && Math.abs(s.blur - t.blur) <= tol.shadow.blur && Math.abs(s.spread - t.spread) <= tol.shadow.spread;
          if (s.color !== t.color || !close) add(`${at} shadow[${i}]`, s, t, roleNames(ref.theme, s.color));
        });
      }
    }
  }
  got.paint.forEach((g, i) => {
    if (!used.has(i)) report.push(`${ctx} paint ${g.kind}${g.text ? ` "${g.text}"` : ''}${g.name ? ` ${g.name}` : ''} @${g.rect.map(Math.round)}: expected absent, got ${fmt(g)}`);
  });
}

/** Box blur by an integral image; one channel as Float64Array. */
function blur(data, w, h, r) {
  const sums = new Float64Array((w + 1) * (h + 1));
  for (let y = 0; y < h; y++) {
    let row = 0;
    for (let x = 0; x < w; x++) {
      row += data[y * w + x];
      sums[(y + 1) * (w + 1) + x + 1] = sums[y * (w + 1) + x + 1] + row;
    }
  }
  const out = new Float64Array(w * h);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const x0 = Math.max(0, x - r), x1 = Math.min(w, x + r + 1), y0 = Math.max(0, y - r), y1 = Math.min(h, y + r + 1);
      const total = sums[y1 * (w + 1) + x1] - sums[y0 * (w + 1) + x1] - sums[y1 * (w + 1) + x0] + sums[y0 * (w + 1) + x0];
      out[y * w + x] = total / ((x1 - x0) * (y1 - y0));
    }
  }
  return out;
}

function gray(png) {
  const out = new Float64Array(png.width * png.height);
  for (let i = 0; i < out.length; i++) {
    const o = i * 4;
    out[i] = 0.299 * png.data[o] + 0.587 * png.data[o + 1] + 0.114 * png.data[o + 2];
  }
  return out;
}

/** Mean SSIM over windows of two blurred greyscale images, 1 when equal. */
function ssim(a, b) {
  if (a.width !== b.width || a.height !== b.height) return 0;
  const { width: w, height: h } = a;
  const { blur: r, window: win } = tol.screenshot;
  const x = blur(gray(a), w, h, r);
  const y = blur(gray(b), w, h, r);
  const c1 = (0.01 * 255) ** 2;
  const c2 = (0.03 * 255) ** 2;
  let total = 0;
  let count = 0;
  for (let y0 = 0; y0 < h; y0 += win) {
    for (let x0 = 0; x0 < w; x0 += win) {
      let n = 0, sx = 0, sy = 0, sxx = 0, syy = 0, sxy = 0;
      for (let j = y0; j < Math.min(h, y0 + win); j++) {
        for (let i = x0; i < Math.min(w, x0 + win); i++) {
          const p = x[j * w + i], q = y[j * w + i];
          n++; sx += p; sy += q; sxx += p * p; syy += q * q; sxy += p * q;
        }
      }
      const mx = sx / n, my = sy / n;
      const vx = sxx / n - mx * mx, vy = syy / n - my * my, cov = sxy / n - mx * my;
      total += ((2 * mx * my + c1) * (2 * cov + c2)) / ((mx * mx + my * my + c1) * (vx + vy + c2));
      count++;
    }
  }
  return total / count;
}

const read = (file) => PNG.sync.read(fs.readFileSync(file));

const files = fs.readdirSync(referenceDir).filter((f) => f.endsWith('.json') && f !== 'tokens.json').sort();
if (files.length === 0) {
  console.error(`No reference recordings in ${referenceDir}`);
  process.exit(1);
}
let frames = 0;
let matching = 0;
const rows = [];
for (const file of files) {
  const ref = JSON.parse(fs.readFileSync(path.join(referenceDir, file), 'utf8'));
  if (only && ref.component !== only) continue;
  const gotFile = path.join(recordingDir, file);
  if (!fs.existsSync(gotFile)) {
    diffs.push(`${ref.component}: no recording at ${gotFile}`);
    continue;
  }
  const got = JSON.parse(fs.readFileSync(gotFile, 'utf8'));
  for (const [name, refFrames] of Object.entries(ref.cases)) {
    const gotFrames = got.cases[name];
    if (!gotFrames) {
      diffs.push(`${ref.component}/${name}: case missing in the recording`);
      continue;
    }
    if (refFrames.length !== gotFrames.length) diffs.push(`${ref.component}/${name}: expected ${refFrames.length} frames, got ${gotFrames.length}`);
    refFrames.forEach((rf, i) => {
      const gf = gotFrames[i];
      if (!gf) return;
      frames++;
      const ctx = `${ref.component}/${name} #${i} ${rf.theme}:${rf.frame}`;
      const report = [];
      if (rf.frame !== gf.frame) report.push(`${ctx} frame name: expected ${rf.frame}, got ${gf.frame}`);
      compareFrame(ctx, rf, gf, report);
      let score = null;
      const refShot = path.join(referenceDir, rf.shot);
      const gotShot = path.join(recordingDir, gf.shot);
      if (fs.existsSync(refShot) && fs.existsSync(gotShot)) {
        score = ssim(read(refShot), read(gotShot));
        if (score < tol.screenshot.minScore) report.push(`${ctx} screenshot: expected similarity >= ${tol.screenshot.minScore}, got ${score.toFixed(3)}`);
      } else report.push(`${ctx} screenshot: missing (${fs.existsSync(refShot) ? 'recording' : 'reference'})`);
      if (report.length) {
        diffs.push(...report);
        failingFrames.push({ ctx, refShot, gotShot, score, report });
      } else matching++;
    });
  }
}

const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');
const html = `<!doctype html><meta charset="utf-8"><title>bb-web parity</title>
<style>body{font:14px system-ui;margin:24px}pre{white-space:pre-wrap}.pair{display:flex;gap:16px;align-items:flex-start}img{border:1px solid #888;max-width:48%}h3{margin-top:32px}</style>
<h1>${matching} of ${frames} frames match</h1>
${failingFrames.map((f) => `<h3>${esc(f.ctx)}${f.score === null ? '' : ` (similarity ${f.score.toFixed(3)})`}</h3><pre>${esc(f.report.join('\n'))}</pre><div class="pair">${[f.refShot, f.gotShot].map((p) => (fs.existsSync(p) ? `<img src="${path.relative(recordingDir, p).replaceAll('\\', '/')}" alt="">` : '<span>no image</span>')).join('')}</div>`).join('\n')}`;
fs.mkdirSync(recordingDir, { recursive: true });
fs.writeFileSync(path.join(recordingDir, 'report.html'), html);

for (const line of diffs) console.log(line);
console.log(`${matching} of ${frames} frames match${diffs.length ? `, ${diffs.length} differences (report: ${path.join(recordingDir, 'report.html')})` : ''}`);
process.exit(diffs.length ? 1 : 0);
