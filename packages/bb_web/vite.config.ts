import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import solid from '@solidjs/vite-plugin';
import { defineConfig, type Plugin } from 'vite';

const here = path.dirname(fileURLToPath(import.meta.url));
const fontDir = path.resolve(here, '../../apps/gallery/assets/fonts');

/** Serves the gallery's font files at /fonts/ in the dev server: the package does not ship them. */
function fonts(): Plugin {
  return {
    name: 'bb-fonts',
    configureServer(server) {
      server.middlewares.use('/fonts', (req, res, next) => {
        const file = path.join(fontDir, decodeURIComponent((req.url ?? '').split('?')[0]!));
        if (!file.startsWith(fontDir) || !fs.existsSync(file) || !fs.statSync(file).isFile()) return next();
        res.setHeader('Content-Type', 'font/ttf');
        res.end(fs.readFileSync(file));
      });
    },
  };
}

export default defineConfig({
  plugins: [solid(), fonts()],
  build: {
    lib: { entry: path.resolve(here, 'src/index.ts'), formats: ['es'], fileName: 'bb-web', cssFileName: 'bb-web' },
    rollupOptions: { external: ['solid-js', '@solidjs/web', /^solid-js\//] },
    sourcemap: true,
  },
});
