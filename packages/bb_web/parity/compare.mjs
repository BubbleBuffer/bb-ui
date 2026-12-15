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
const referenceDir = path.resolve(option('--reference') ?? path.join(root, '../../parity/reference'));
const recordingDir = path.resolve(option('--recording') ?? path.join(root, 'build/parity'));
const toleranceFile = option('--tolerance') ?? [path.join(root, '../../parity/tolerance.json'), path.join(here, 'tolerance.json')].find((f) => fs.existsSync(f));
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

  const n = Math.max(ref.semantics.length, got.semantics.length);
  if (ref.semantics.length !== got.semantics.length) {
    add('semantics count', `${ref.semantics.length} [${ref.semantics.map((s) => `${s.role}:${s.label ?? s.id ?? ''}`)}]`, `${got.semantics.length} [${got.semantics.map((s) => `${s.role}:${s.label ?? s.id ?? ''}`)}]`);
  } else {
    for (let i = 0; i < n; i++) {
      const r = ref.semantics[i];
      const g = got.semantics[i];
      const at = `semantics[${i}] ${r.role}${r.label ? ` "${r.label}"` : ''}`;
      for (const key of ['role', 'id', 'label', 'value', 'obscured', 'selected', 'enabled', 'focused']) exact(`${at} ${key}`, r[key], g[key]);
      if (!sameRect(r.rect, g.rect)) add(`${at} rect`, r.rect, g.rect);
    }
  }

  // Paint entries are matched by kind and nearest rectangle.
  const used = new Set();
  const centre = (r) => [r[0] + r[2] / 2, r[1] + r[3] / 2];
  for (const r of ref.paint) {
    let best = -1;
    let bestD = Infinity;
    got.paint.forEach((g, i) => {
      if (used.has(i) || g.kind !== r.kind) return;
      const [a, b] = centre(r.rect);
      const [c, d] = centre(g.rect);
      const dist = Math.hypot(a - c, b - d) + (r.kind === 'text' && r.text !== g.text ? 1000 : 0);
      if (dist < bestD) [best, bestD] = [i, dist];
    });
    const at = `paint ${r.kind}${r.text ? ` "${r.text}"` : ''}${r.name ? ` ${r.name}` : ''} @${r.rect.map(Math.round)}`;
    if (best < 0) {
      add(`${at}`, 'present', 'missing');
      continue;
    }
    used.add(best);
    const g = got.paint[best];
    if (!sameRect(r.rect, g.rect, r.kind === 'text' ? 'textRect' : 'rect')) add(`${at} rect`, r.rect, g.rect);
    for (const key of ['fill', 'color']) {
      if (r[key] !== undefined || g[key] !== undefined) exact(`${at} ${key}`, r[key], g[key], r[key] ? roleNames(ref.theme, r[key]) : '');
    }
    for (const key of ['text', 'family', 'size', 'weight', 'line', 'name', 'stroke', 'width']) {
      if (r[key] !== undefined || g[key] !== undefined) exact(`${at} ${key}`, r[key], g[key]);
    }
    if (r.radius || g.radius) {
      const rr = r.radius ?? [0, 0, 0, 0];
      const gr = g.radius ?? [0, 0, 0, 0];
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
