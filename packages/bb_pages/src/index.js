// bb-pages: finished static pages from Markdown files.
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import path from 'node:path/posix';
import { atom } from './feed.js';
import { checkFields, splitFrontMatter } from './fields.js';
import { encodePath, escape, humanize, relative } from './html.js';
import { findPage, resolveLink } from './links.js';
import { createMarkdown, parsePage, renderPage } from './markdown.js';
import * as parts from './parts.js';
import { PagesError } from './problems.js';
import { card, layout, templates } from './templates.js';

export { PagesError, card, escape, layout, templates };

/**
 * @typedef {{path: string, text: string}} Source a Markdown file; `path` is inside the content folder, with `/`
 * @typedef {{path: string, html: string} | {path: string, from: string}} Output
 *   A file of the site with its text (pages, styles, scripts, the feed), or one
 *   to copy: `from` is its path from the content folder.
 * @typedef {{family: string, src: string, weight?: string, style?: string}} Font
 *
 * @typedef {object} Config
 * @property {string} [name] the site's name; the title of its first page otherwise
 * @property {string} [url] where the site will be, for the feed and canonical links
 * @property {string} [lang] `en` by default
 * @property {Record<string, string>} [nav] label to address, instead of Projects, Blog and Wiki
 * @property {string} [icon] the browser tab's icon
 * @property {Font[]} [fonts]
 * @property {'home'|'project'|'post'|'wiki'} [template] for every file, whatever its folder
 * @property {string[]} [include] globs of the Markdown files to use, `!` in front leaves out
 * @property {string} [source] address of the content folder in a repository, for links to files that are not pages
 * @property {boolean} [html] lets raw HTML in Markdown through
 * @property {boolean} [drafts] builds pages with `published: false` too
 * @property {boolean} [loose] broken links are warnings
 * @property {Record<string, (data: any, tools: PartTools) => string>} [parts]
 * @property {Record<string, (page: Page) => string>} [templates] home, project, post, blog, wiki
 * @property {string[]} [styles] more style sheets, for the site's own parts
 * @property {string[]} [scripts] more scripts, for the site's own parts
 *
 * @typedef {object} PartTools
 * @property {Page} page
 * @property {(text: unknown) => string} escape
 * @property {(href: string) => string} link checks an address and makes it fit this page
 * @property {(src: string) => string} image the same for a picture, which is copied
 * @property {(name: string) => CardItem} find a page by title, file name or path
 *
 * @typedef {{href: string, title: string, text?: string, stage?: string, icon?: string, tint?: string, project?: boolean}} CardItem
 * @typedef {{label: string, href: string, current?: boolean}} Link
 *
 * @typedef {object} Page what a template gets
 * @property {string} template
 * @property {string} out the path of the finished page
 * @property {string} title
 * @property {string} headingHtml the title as HTML
 * @property {{id: string}} [heading]
 * @property {string} content the text as HTML
 * @property {{level: number, id: string, text: string}[]} headings
 * @property {Record<string, any>} data the front matter
 * @property {any} site `name`, `config` and the paths of the shared files
 * @property {(file: string) => string} to the relative URL of a file of the site
 * @property {Link[]} nav
 * @property {boolean} hasCode
 * @property {string} [icon] project: URL of its icon
 * @property {Link[]} [links] project
 * @property {CardItem[]} [related] project
 * @property {CardItem[]} [projects] home
 * @property {{href: string, title: string, date?: string, description?: string}[]} [posts] blog
 * @property {{out: string, title: string}} [previous] post, wiki
 * @property {{out: string, title: string}} [next] post, wiki
 * @property {any} [tree] wiki
 * @property {{title: string, href?: string}[]} [trail] wiki: the folders above it
 * @property {{out: string, title: string}[]} [linkedFrom] wiki
 */

const CONFIG = ['name', 'url', 'lang', 'nav', 'icon', 'fonts', 'template', 'include', 'source', 'html', 'drafts', 'loose', 'parts', 'templates', 'styles', 'scripts'];
const FOLDERS = { projects: 'project', blog: 'post', wiki: 'wiki' };

const asset = (file) => readFileSync(new URL(file, import.meta.url), 'utf8');
const CSS = `${asset('generated/tokens.css')}\n${asset('styles/pages.css')}`;
const COPY = asset('client/copy.js');
const SEARCH = asset('client/search.js');

const byTitle = new Intl.Collator('en', { numeric: true, sensitivity: 'base' }).compare;
const byOrder = (a, b) => (a.data.order ?? Infinity) - (b.data.order ?? Infinity) || byTitle(a.title, b.title);
// Infinity - Infinity is NaN, which `||` skips.

/**
 * Renders a whole site. Reads and writes no files of the site.
 * @param {{pages: Source[], config?: Config, files?: Iterable<string>, onWarn?: (problem: import('./problems.js').Problem) => void}} input
 *   `files` are the paths of all files in the content folder. With them, links
 *   to files that are not there are errors.
 * @returns {Output[]}
 * @throws {PagesError} with every problem found
 */
export function renderSite({ pages: sources, config = {}, files, onWarn }) {
  const problems = [];
  const site = createSite(config, files, problems, onWarn);
  checkConfig(site);
  if (problems.length) throw new PagesError(problems);

  const md = createMarkdown(config);
  for (const source of sources) addPage(site, md, source);
  addGenerated(site);
  site.name = config.name ?? site.byOut.get('index.html')?.title ?? site.pages[0]?.title ?? 'Home';

  const of = (template) => site.pages.filter((page) => page.template === template);
  const posts = of('post').sort((a, b) => (b.data.date ?? '').localeCompare(a.data.date ?? '') || byTitle(a.title, b.title));
  const projects = of('project').sort(byOrder);
  const wiki = of('wiki');
  const tree = buildTree(wiki);
  const reading = flatten(tree);
  if (config.url && posts.length) site.feed = 'blog/atom.xml';
  site.start = site.byOut.has('index.html') ? 'index.html' : (reading[0] ?? site.pages[0])?.out ?? 'index.html';

  for (const page of site.pages) {
    Object.assign(page, { site, linkedFrom: new Set(), to: (file) => toFile(page, file) });
  }
  for (const page of site.pages) renderPage(md, site, page);

  const nav = navigation(site, { projects, posts, reading });
  const neighbours = (list, page, back, forward) => {
    const at = list.indexOf(page);
    return { previous: list[at + back], next: list[at + forward] };
  };
  const extras = {
    home: (page) => ({ projects: projects.map((target) => site.cardOf(page, target)) }),
    project: (page) => ({
      icon: page.data.icon && iconOf(site, page, page),
      links: Object.entries(page.data.links ?? {}).map(([label, href]) => ({ label, href: resolveLink(site, page, href, { line: page.lines.links }).href })),
      related: related(site, page, projects),
    }),
    post: (page) => neighbours(posts, page, 1, -1),
    blog: (page) => ({
      posts: posts.map((target) => ({ href: page.to(target.out), title: target.title, date: target.data.date, description: target.data.description })),
    }),
    wiki: (page) => ({ ...neighbours(reading, page, -1, 1), tree, trail: trail(tree, page) }),
  };
  const outputs = site.pages.map((page) => {
    page.linkedFrom = [...page.linkedFrom].sort((a, b) => byTitle(a.title, b.title));
    Object.assign(page, extras[page.template](page), { nav: nav(page) });
    return page;
  }).map((page) => ({ path: page.out, html: (config.templates?.[page.template] ?? templates[page.template])(page) }));
  if (problems.length) throw new PagesError(problems.sort((a, b) => a.file.localeCompare(b.file) || (a.line ?? 0) - (b.line ?? 0)));

  outputs.push({ path: 'assets/pages.css', html: fontFaces(site) + CSS });
  if (site.pages.some((page) => page.hasCode)) outputs.push({ path: 'assets/copy.js', html: COPY });
  if (wiki.length) outputs.push({ path: 'assets/search.js', html: SEARCH }, { path: site.searchIndex, html: searchIndex(reading, tree) });
  if (site.feed) outputs.push({ path: site.feed, html: atom(site, posts) });
  for (const [to, from] of site.copies) outputs.push({ path: to, from });
  return outputs;
}

function createSite(config, files, problems, onWarn) {
  const list = files && new Set(files);
  const folders = new Set(['.']);
  for (const file of list ?? []) {
    for (let dir = path.dirname(file); dir !== '.' && !folders.has(dir); dir = path.dirname(dir)) folders.add(dir);
  }
  const fail = (file, line, message) => problems.push({ file, line, message });
  const site = {
    config,
    name: '',
    start: 'index.html',
    pages: [],
    byPath: new Map(),
    byOut: new Map(),
    unpublished: new Set(),
    files: list,
    folders,
    copies: new Map(),
    parts: { gallery: parts.gallery, cards: parts.cards, ...config.parts },
    styles: [],
    scripts: [],
    copyScript: 'assets/copy.js',
    searchScript: 'assets/search.js',
    searchIndex: 'assets/search-index.js',
    versions: new Map(),
    fail,
    broken: (file, line, message) => (config.loose ? onWarn?.({ file, line, message }) : fail(file, line, message)),
    cardOf: (page, target) => ({
      href: page.to(target.out),
      title: target.title,
      text: target.data.tagline ?? target.data.description,
      stage: target.data.stage,
      tint: target.data.tint,
      icon: target.data.icon && iconOf(site, page, target),
      project: target.template === 'project',
    }),
  };
  return site;
}

function checkConfig(site) {
  const { config } = site;
  const bad = (message) => site.fail('config', undefined, message);
  for (const key of Object.keys(config)) {
    if (!CONFIG.includes(key)) bad(`unknown field "${key}"; allowed: ${CONFIG.join(', ')}`);
  }
  for (const key of Object.keys(config.templates ?? {})) {
    if (!Object.hasOwn(templates, key)) bad(`unknown template "${key}"; there is: ${Object.keys(templates).join(', ')}`);
  }
  if (config.template && !['home', 'project', 'post', 'wiki'].includes(config.template)) bad('"template" must be one of: home, project, post, wiki');
  if (config.url && !/^https?:\/\//.test(config.url)) bad('"url" must start with https://');
  const copy = (file, folder) => {
    if (/^https?:/.test(file)) return file;
    const to = `assets/${folder}${path.basename(file)}`;
    if (site.copies.has(to) && site.copies.get(to) !== file) bad(`two files would become ${to}`);
    site.copies.set(to, file);
    return to;
  };
  site.styles = ['assets/pages.css', ...(config.styles ?? []).map((file) => copy(file, 'site/'))];
  site.scripts = (config.scripts ?? []).map((file) => copy(file, 'site/'));
  site.fonts = (config.fonts ?? []).map((font) => ({ ...font, file: copy(font.src, 'fonts/') }));
  if (config.icon) site.config = { ...config, icon: copy(config.icon, 'site/') };
  for (const [name, text] of [['assets/pages.css', fontFaces(site) + CSS], ['assets/copy.js', COPY], ['assets/search.js', SEARCH]]) {
    site.versions.set(name, createHash('sha256').update(text).digest('hex').slice(0, 8));
  }
}

const toFile = (page, file) => {
  if (/^https?:/.test(file)) return file;
  const version = page.site.versions.get(file);
  return relative(page.out, file) + (version ? `?v=${version}` : '');
};

const isIndex = (file) => /^(index|readme)\.md$/i.test(path.basename(file));

function addPage(site, md, { path: file, text }) {
  const { data, body, lines, problem } = splitFrontMatter(text);
  if (problem) return site.fail(file, problem.line, problem.message);
  const folder = file.split('/')[0];
  const base = site.config.template
    ?? (file.toLowerCase() === 'index.md' || (isIndex(file) && path.dirname(file) === 'projects') ? 'home' : FOLDERS[folder] ?? 'wiki');
  let template = data.template ?? base;
  if (template === 'post' && isIndex(file) && path.dirname(file) === 'blog') template = 'blog';
  const wrong = checkFields(['home', 'project', 'post', 'wiki', 'blog'].includes(template) ? template : base, data, lines);
  for (const { line, message } of wrong) site.fail(file, line, message);
  if (wrong.length) return undefined;
  if (data.published === false && !site.config.drafts) return site.unpublished.add(file);

  const dir = path.dirname(file);
  const name = isIndex(file) ? (dir === '.' ? 'index' : path.basename(dir)) : path.basename(file).replace(/\.md$/i, '');
  const page = { path: file, out: path.join(dir, isIndex(file) ? 'index.html' : file.replace(/^.*\//, '').replace(/\.md$/i, '.html')), name, template, data, lines, body };
  parsePage(md, page);
  page.title = data.title ?? page.title ?? (name === 'index' ? site.config.name ?? 'Home' : humanize(name));
  return register(site, page);
}

function register(site, page) {
  const other = site.byOut.get(page.out);
  if (other) return site.fail(page.path, undefined, `gives the same page as ${other.path}: ${page.out}`);
  site.pages.push(page);
  site.byOut.set(page.out, page);
  if (page.path) site.byPath.set(page.path, page);
  return page;
}

/** The list of posts, and a home page when there are projects without one. */
function addGenerated(site) {
  const has = (template) => site.pages.some((page) => page.template === template);
  const add = (out, template, title) => register(site, {
    path: undefined, out, name: title.toLowerCase(), template, title, data: {}, lines: {}, tokens: [], headings: [], ids: new Set(), words: '',
  });
  if (has('post') && !site.byOut.has('blog/index.html')) add('blog/index.html', 'blog', 'Blog');
  if ((has('project') || has('post')) && !site.byOut.has('index.html')) add('index.html', 'home', site.config.name ?? 'Home');
}

const iconOf = (site, page, target) =>
  resolveLink(site, page, target.data.icon, { line: target.lines.icon, picture: true, from: target.path }).href;

function related(site, page, projects) {
  return (page.data.related ?? []).flatMap((name) => {
    const { page: target, problem } = findPage(site, name, projects);
    if (target) return [site.cardOf(page, target)];
    const draft = [...site.unpublished].some((file) => file.replace(/^.*\//, '').replace(/\.md$/i, '').toLowerCase() === name.toLowerCase());
    if (!draft) site.fail(page.path, page.lines.related, `"related": ${problem}`);
    return [];
  });
}

function navigation(site, { projects, posts, reading }) {
  const own = site.config.nav;
  const start = site.byOut.get('index.html');
  const items = own ? [] : [
    projects.length && start?.template === 'home' && ['Projects', 'index.html', '#bbp-projects', 'project'],
    posts.length && ['Blog', 'blog/index.html', '', 'post', 'blog'],
    reading.length && reading[0] !== start && ['Wiki', reading[0].out, '', 'wiki'],
  ].filter(Boolean);
  return (page) => (own
    ? Object.entries(own).map(([label, href]) => {
      const found = resolveLink(site, page, /^([a-z][a-z0-9+.-]*:|[/#])/i.test(href) ? href : `/${href}`, { from: 'config' });
      return { label, href: found.href, current: found.page === page };
    })
    : items.map(([label, out, hash, ...kinds]) => ({ label, href: page.to(out) + hash, current: kinds.includes(page.template) })));
}

/** The wiki's folders as a tree. A folder's own page is its README.md or index.md. */
function buildTree(pages) {
  const top = pages.length && pages.every((page) => page.path.startsWith('wiki/')) ? 'wiki' : '.';
  const node = (title) => ({ title, page: undefined, children: [], data: {} });
  const root = node('');
  const folders = new Map([[top, root]]);
  const folder = (dir) => {
    if (!folders.has(dir)) {
      const made = node(humanize(path.basename(dir)));
      folders.set(dir, made);
      folder(path.dirname(dir)).children.push(made);
    }
    return folders.get(dir);
  };
  for (const page of pages) {
    const dir = path.dirname(page.path);
    const own = { title: page.title, menu: page.data.menu, page, data: page.data };
    if (isIndex(page.path)) Object.assign(folder(dir), own);
    else folder(dir).children.push({ ...node(''), ...own });
  }
  for (const { children } of folders.values()) children.sort(byOrder);
  return root;
}

const flatten = (node) => [...(node.page ? [node.page] : []), ...node.children.flatMap(flatten)];

function trail(tree, page) {
  const find = (node) => {
    if (node.page === page) return [];
    for (const child of node.children) {
      const below = find(child);
      if (below) return [node, ...below];
    }
    return undefined;
  };
  return (find(tree) ?? []).filter((node) => node.title)
    .map((node) => ({ title: node.title, href: node.page && page.to(node.page.out) }));
}

/** A script instead of JSON, so the search also works from a folder on disk. */
function searchIndex(pages, tree) {
  const entries = pages.map((page) => ({
    url: encodePath(page.out),
    title: page.title,
    in: trail(tree, page).slice(tree.page ? 1 : 0).map(({ title }) => title).join(' / '),
    text: page.words,
  }));
  return `window.bbPagesIndex = ${JSON.stringify(entries)};\n`;
}

function fontFaces(site) {
  const quote = (text) => `"${String(text).replace(/["\\\n<]/g, '')}"`;
  return site.fonts.map(({ family, file, weight = '400', style = 'normal' }) => {
    const url = /^https?:/.test(file) ? file : encodePath(file.replace(/^assets\//, ''));
    return `@font-face { font-family: ${quote(family)}; src: url(${quote(url)}); font-weight: ${weight}; font-style: ${style}; font-display: swap; }\n`;
  }).join('');
}
