// `bb-pages build` and `bb-pages dev`.
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { parseArgs } from 'node:util';
import { pathToFileURL } from 'node:url';
import { PagesError, renderSite } from './index.js';
import { describe } from './problems.js';

const USAGE = `bb-pages build <content folder> --out <folder> [--config <file>] [--drafts] [--loose]
bb-pages dev <content folder> [--port 4321] [--config <file>] [--drafts] [--loose]`;
const CONFIG = 'bb-pages.config.js';
/** The files a build wrote, so the next one can remove those that are gone. */
const WRITTEN = '.bb-pages';
const SKIP = new Set(['node_modules', 'build', 'dist', 'coverage']);
const TYPES = {
  '.html': 'text/html', '.css': 'text/css', '.js': 'text/javascript', '.xml': 'application/atom+xml', '.svg': 'image/svg+xml',
  '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.webp': 'image/webp', '.avif': 'image/avif', '.gif': 'image/gif',
  '.woff2': 'font/woff2', '.ttf': 'font/ttf', '.otf': 'font/otf', '.json': 'application/json', '.txt': 'text/plain', '.mp4': 'video/mp4',
};

/** @param {string[]} argv @returns {Promise<number>} the exit code */
export async function run(argv) {
  let args;
  try {
    args = parseArgs({
      args: argv,
      allowPositionals: true,
      options: {
        out: { type: 'string' }, config: { type: 'string' }, port: { type: 'string', default: '4321' },
        drafts: { type: 'boolean' }, loose: { type: 'boolean' }, help: { type: 'boolean', short: 'h' },
      },
    });
  } catch (e) {
    console.error(`${e.message}\n\n${USAGE}`);
    return 2;
  }
  const { values, positionals: [command, folder, ...rest] } = args;
  if (values.help) {
    console.log(USAGE);
    return 0;
  }
  if (!['build', 'dev'].includes(command) || !folder || rest.length || (command === 'build' && !values.out)) {
    console.error(USAGE);
    return 2;
  }
  const options = { ...values, folder: path.resolve(folder), out: values.out && path.resolve(values.out) };
  if (!fs.statSync(options.folder, { throwIfNoEntry: false })?.isDirectory()) {
    console.error(`no such folder: ${options.folder}`);
    return 2;
  }
  return command === 'build' ? build(options) : dev(options);
}

async function readConfig({ folder, config, drafts, loose }) {
  const file = config ? path.resolve(config) : path.join(folder, CONFIG);
  const stat = fs.statSync(file, { throwIfNoEntry: false });
  if (!stat && config) throw new Error(`no such config: ${file}`);
  const own = stat ? (await import(`${pathToFileURL(file)}?${stat.mtimeMs}`)).default : {};
  return { ...own, ...(drafts && { drafts }), ...(loose && { loose }) };
}

/** Every file below the folder, with `/`, without hidden and built ones. */
function listFiles(folder, out) {
  const files = [];
  const walk = (dir, prefix) => {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
      const full = path.join(dir, entry.name);
      if (entry.name.startsWith('.') || SKIP.has(entry.name) || full === out) continue;
      if (entry.isDirectory()) walk(full, `${prefix}${entry.name}/`);
      else if (entry.isFile()) files.push(prefix + entry.name);
    }
  };
  walk(folder, '');
  return files;
}

/** A glob with `*`, `**` and `{a,b}` as a test. */
function glob(pattern) {
  const source = pattern.replace(/\*\*\/|\*\*|\*|\{[^}]*\}|[\\^$.|?+()[\]]/g, (part) => {
    if (part === '**/') return '(?:.*/)?';
    if (part === '**') return '.*';
    if (part === '*') return '[^/]*';
    if (part[0] === '{') return `(?:${part.slice(1, -1).split(',').map((s) => s.replace(/[.+?^$()|[\]\\]/g, '\\$&')).join('|')})`;
    return `\\${part}`;
  });
  const test = new RegExp(`^${source}$`);
  return (file) => test.test(file);
}

function chosen(files, include = ['**']) {
  const rules = include.map((rule) => ({ out: rule.startsWith('!'), test: glob(rule.replace(/^!/, '')) }));
  return files.filter((file) => /\.md$/i.test(file) && rules.reduce((is, rule) => (rule.test(file) ? !rule.out : is), false));
}

async function render(options) {
  const config = await readConfig(options);
  const files = listFiles(options.folder, options.out);
  const pages = chosen(files, config.include).map((file) => ({ path: file, text: fs.readFileSync(path.join(options.folder, file), 'utf8') }));
  if (!pages.length) throw new Error(`no Markdown files in ${options.folder}`);
  return renderSite({ pages, files, config, onWarn: (problem) => console.warn(`warning: ${describe(problem)}`) });
}

const report = (error) => {
  if (error instanceof PagesError) {
    return `${error.message}\n${error.problems.length} ${error.problems.length === 1 ? 'problem' : 'problems'}`;
  }
  return error.stack ?? String(error);
};

async function build(options) {
  let outputs;
  try {
    outputs = await render(options);
  } catch (error) {
    console.error(report(error));
    return 1;
  }
  const { out, folder } = options;
  if (out === folder || folder.startsWith(out + path.sep)) {
    console.error('--out must not be the content folder or one above it');
    return 2;
  }
  const list = path.join(out, WRITTEN);
  const before = fs.existsSync(list) ? fs.readFileSync(list, 'utf8').split('\n').filter(Boolean) : [];
  if (!before.length && fs.existsSync(out) && fs.readdirSync(out).length) {
    console.error(`${out} has files that bb-pages did not write; empty it or choose another folder`);
    return 2;
  }
  const now = new Set(outputs.map((output) => output.path));
  for (const file of before) {
    const full = path.resolve(out, file);
    if (!now.has(file) && full.startsWith(out + path.sep)) fs.rmSync(full, { force: true });
  }
  fs.mkdirSync(out, { recursive: true });
  // Written first: a build that stops halfway can be cleaned up by the next.
  fs.writeFileSync(list, [...new Set([...before, ...now])].join('\n'));
  for (const output of outputs) {
    const full = path.join(out, output.path);
    fs.mkdirSync(path.dirname(full), { recursive: true });
    if ('html' in output) fs.writeFileSync(full, output.html);
    else fs.copyFileSync(path.resolve(folder, output.from), full);
  }
  fs.writeFileSync(list, [...now].join('\n'));
  const pages = outputs.filter((output) => output.path.endsWith('.html')).length;
  console.log(`${pages} pages, ${outputs.length - pages} other files in ${out}`);
  return 0;
}

const RELOAD = '<script>new EventSource("/_bb-pages").onmessage = () => location.reload();</script>';

async function dev(options) {
  const port = Number(options.port);
  let site = new Map();
  let problem = '';
  const open = new Set();
  const update = async () => {
    try {
      site = new Map((await render(options)).map((output) => [output.path, output]));
      problem = '';
      console.log(`${new Date().toLocaleTimeString()} ${site.size} files`);
    } catch (error) {
      problem = report(error);
      console.error(problem);
    }
    for (const response of open) response.write('data: \n\n');
  };
  await update();

  const server = http.createServer((request, response) => {
    // Only this computer: a page elsewhere must not read drafts through a name that points here.
    if (!/^(localhost|127\.0\.0\.1)(:\d+)?$/.test(request.headers.host ?? '')) return response.writeHead(403).end();
    const send = (status, type, body) => response.writeHead(status, { 'content-type': `${type}; charset=utf-8`, 'cache-control': 'no-store' }).end(body);
    let file;
    try {
      file = decodeURIComponent(new URL(request.url, 'http://localhost').pathname).slice(1);
    } catch {
      return send(400, 'text/plain', 'Bad address');
    }
    if (file === '_bb-pages') {
      response.writeHead(200, { 'content-type': 'text/event-stream', 'cache-control': 'no-store' }).write('\n');
      open.add(response);
      return request.on('close', () => open.delete(response));
    }
    const type = TYPES[path.extname(file).toLowerCase()] ?? 'application/octet-stream';
    if (problem && (type === 'text/html' || !path.extname(file))) {
      const text = problem.replaceAll('&', '&amp;').replaceAll('<', '&lt;');
      return send(500, 'text/html', `<!doctype html><title>bb-pages</title><pre>${text}</pre>${RELOAD}`);
    }
    if (!file || file.endsWith('/')) file += 'index.html';
    const output = site.get(file);
    if (!output) return site.has(`${file}/index.html`) ? response.writeHead(302, { location: `/${encodeURI(file)}/` }).end() : send(404, 'text/plain', 'Not found');
    if ('html' in output) return send(200, TYPES[path.extname(file)], file.endsWith('.html') ? output.html.replace('</body>', () => `${RELOAD}</body>`) : output.html);
    return fs.readFile(path.resolve(options.folder, output.from), (error, body) => (error
      ? send(404, 'text/plain', 'Not found') : response.writeHead(200, { 'content-type': type, 'cache-control': 'no-store' }).end(body)));
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject).listen(port, '127.0.0.1', resolve);
  });
  console.log(`http://localhost:${server.address().port}`);

  let timer;
  const changed = (_event, file) => {
    if (file && /(^|[\\/])(\.|(node_modules|build|dist|coverage)([\\/]|$))/.test(file)) return;
    clearTimeout(timer);
    timer = setTimeout(update, 100);
  };
  fs.watch(options.folder, { recursive: true }, changed);
  if (options.config) fs.watch(path.resolve(options.config), changed);
  return new Promise(() => {});
}
