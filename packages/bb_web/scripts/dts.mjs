// Declaration emit keeps the `.ts` / `.tsx` of relative imports; consumers
// resolve `.js`. Rewrites them in dist/**/*.d.ts.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const dist = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../dist');

function walk(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full);
    else if (entry.name.endsWith('.d.ts')) {
      const text = fs.readFileSync(full, 'utf8');
      fs.writeFileSync(full, text.replace(/(from\s+['"]\.{1,2}\/[^'"]*)\.tsx?(['"])/g, '$1.js$2'));
    }
  }
}
walk(dist);
