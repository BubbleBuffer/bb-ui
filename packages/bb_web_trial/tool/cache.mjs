// Puts a fingerprint of the content into the names of a built site's files, so
// that a browser can keep each one for good and a changed file has a new name.
// Pages keep their names: the server lets browsers ask whether they changed.
//
//   node tool/cache.mjs <built site>
//
// Run it once, on the finished site. A file no page names keeps its name.
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const named = /\.[0-9a-f]{12}\.\w+$/;
const reference = /[\w./%-]+\.(?:js|json|css|woff2|ttf|png|webp|jpg|svg)\b/g;

export function fingerprint(root) {
  const all = fs.readdirSync(root, { recursive: true, withFileTypes: true }).filter((f) => f.isFile())
    .map((f) => path.relative(root, path.join(f.parentPath, f.name)).replaceAll('\\', '/'));
  const files = new Set(all.filter((f) => !f.endsWith('.html')));
  const renamed = new Map();
  const open = new Set();

  // A reference in a script or in data is resolved from the site's root, one
  // in a page or a style sheet from its own folder (or the folder a page names
  // as its base), as the browser does it.
  const rewrite = (file, text) => {
    const base = file.endsWith('.html') ? text.match(/<base href="([^":]*\/)"/)?.[1] : undefined;
    const from = /\.(html|css)$/.test(file) ? path.posix.join(path.posix.dirname(file), base ?? '') : '.';
    return text.replace(reference, (found) => {
      const target = path.posix.normalize(found.startsWith('/') ? found.slice(1) : path.posix.join(from, decodeURI(found)));
      return files.has(target) ? found.slice(0, found.lastIndexOf('/') + 1) + path.posix.basename(settle(target)) : found;
    });
  };
  // What a file names is settled first, so its own fingerprint covers that too.
  const settle = (file) => {
    if (renamed.has(file)) return renamed.get(file);
    if (named.test(file)) return file;
    if (open.has(file)) throw new Error(`${file} names itself through another file`);
    open.add(file);
    let body = fs.readFileSync(path.join(root, file));
    if (/\.(js|css|json|svg)$/.test(file)) body = Buffer.from(rewrite(file, body.toString('utf8')));
    const { dir, name, ext } = path.posix.parse(file);
    const to = path.posix.join(dir, `${name}.${createHash('sha256').update(body).digest('hex').slice(0, 12)}${ext}`);
    fs.writeFileSync(path.join(root, to), body);
    renamed.set(file, to);
    return to;
  };

  for (const page of all.filter((f) => f.endsWith('.html'))) {
    const at = path.join(root, page);
    fs.writeFileSync(at, rewrite(page, fs.readFileSync(at, 'utf8')));
  }
  for (const file of renamed.keys()) fs.rmSync(path.join(root, file));
  return renamed;
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  if (!process.argv[2]) throw new Error('usage: node tool/cache.mjs <built site>');
  console.log(`${fingerprint(process.argv[2]).size} files named by their content`);
}
