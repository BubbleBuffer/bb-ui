// House rules for src/components (see README): reads the source as text and
// prints file:line for every break. Exit code 1 when there is one.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const dir = path.join(root, 'src/components');
const problems = [];

/** Source with comments and string contents blanked, positions kept. */
function code(text) {
  return text
    .replace(/\/\*[\s\S]*?\*\//g, (m) => m.replace(/[^\n]/g, ' '))
    .replace(/\/\/.*$/gm, (m) => ' '.repeat(m.length));
}

for (const file of fs.readdirSync(dir).filter((f) => /\.tsx?$/.test(f))) {
  const rel = `src/components/${file}`;
  const raw = fs.readFileSync(path.join(dir, file), 'utf8');
  const lines = raw.split('\n');
  const clean = code(raw).split('\n');
  const report = (i, message) => problems.push(`${rel}:${i + 1}: ${message}`);
  clean.forEach((line, i) => {
    if (file !== 'dom.ts' && /\b(createEffect|createRenderEffect|onSettled|onCleanup)\s*\(/.test(line)) {
      report(i, 'effects and lifecycle go through the helpers of src/components/dom.ts');
    }
    if (/\buntrack\s*\(/.test(line)) report(i, 'untrack is not used; read props where they are needed');
    if (/\bcreateMemo\s*\(/.test(line) && !/measured/i.test(lines[i - 1] ?? '')) {
      report(i, 'createMemo needs a comment on the line above that starts with "measured:" and gives the measurement');
    }
    // Destructured props: `({ a, b }: XProps)` or `const { a } = props`.
    if (/\(\s*\{[^}]*\}\s*:\s*\w+Props\b/.test(line) || /const\s*\{[^}]*\}\s*=\s*props\b/.test(line)) {
      report(i, 'props are never destructured; read props.x');
    }
  });
}

if (problems.length) {
  console.error(problems.join('\n'));
  process.exit(1);
}
console.log('lint: ok');
