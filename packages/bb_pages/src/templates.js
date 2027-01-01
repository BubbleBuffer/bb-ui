// The pages. Every template is a function of the page that returns HTML, and a
// site can replace each one: `config.templates.post = (page) => html`.
import { absolute, escape } from './html.js';

/** @typedef {import('./index.js').Page} Page */

/**
 * The whole document around a page: head, header with the site's links, main.
 * @param {Page} page @param {string} main @param {{kind?: string}} [options]
 */
export function layout(page, main, { kind = page.template } = {}) {
  const { site } = page;
  const { config } = site;
  const title = page.title === site.name ? site.name : `${page.title} · ${site.name}`;
  const description = page.data.description ?? page.data.tagline;
  const head = [
    '<meta charset="utf-8">',
    '<meta name="viewport" content="width=device-width, initial-scale=1">',
    `<title>${escape(title)}</title>`,
    description && `<meta name="description" content="${escape(description)}">`,
    config.url && `<link rel="canonical" href="${escape(absolute(config.url, page.out))}">`,
    site.feed && `<link rel="alternate" type="application/atom+xml" title="${escape(site.name)}" href="${escape(page.to(site.feed))}">`,
    `<link rel="icon" href="${config.icon ? escape(page.to(config.icon)) : 'data:,'}">`,
    ...site.styles.map((file) => `<link rel="stylesheet" href="${escape(page.to(file))}">`),
    ...[page.hasCode && site.copyScript, kind === 'wiki' && site.searchScript, ...site.scripts]
      .filter(Boolean).map((file) => `<script defer src="${escape(page.to(file))}"></script>`),
  ].filter(Boolean);
  const nav = page.nav.map(({ label, href, current }) =>
    `<a href="${escape(href)}"${current ? ' aria-current="true"' : ''}>${escape(label)}</a>`).join('');
  return `<!doctype html>
<html lang="${escape(config.lang ?? 'en')}">
<head>
${head.join('\n')}
</head>
<body class="bbp-${kind}">
<a class="bbp-skip" href="#bbp-main">Skip to content</a>
<header class="bbp-top"><a class="bbp-site" href="${escape(page.to(site.start))}">${escape(site.name)}</a>${nav ? `<nav aria-label="Site">${nav}</nav>` : ''}</header>
<main id="bbp-main">
${main}
</main>
</body>
</html>
`;
}

const h1 = (page) => `<h1${page.heading ? ` id="${escape(page.heading.id)}"` : ''}>${page.headingHtml}</h1>`;
const prose = (page) => (page.content.trim() ? `<div class="bbp-prose">\n${page.content}</div>` : '');

/** The picture of a project, or the first letter of its name. */
const icon = ({ icon: src, title, tint = 'butter' }) =>
  `<span class="bbp-icon bbp-tint-${tint}">${src ? `<img src="${escape(src)}" alt="">` : `<span aria-hidden="true">${escape([...title][0])}</span>`}</span>`;

/** @param {{href: string, title: string, text?: string, stage?: string, icon?: string, tint?: string, project?: boolean}} item */
export function card(item) {
  return `<article class="bbp-card${item.tint ? ` bbp-tint-${escape(item.tint)}` : ''}"><div>`
    + `<div class="bbp-card-head">${item.project ? icon(item) : ''}<div><h3><a href="${escape(item.href)}">${escape(item.title)}</a></h3>`
    + `${item.stage ? `<p>${escape(item.stage)}</p>` : ''}</div></div>`
    + `${item.text ? `<p>${escape(item.text)}</p>` : ''}</div></article>`;
}

const cardGrid = (items) => `<div class="bbp-cards" data-count="${items.length}">${items.map(card).join('')}</div>`;

/** @param {Page} page */
export function home(page) {
  const { projects } = page;
  return layout(page, [
    `<div class="bbp-intro">${h1(page)}${page.data.tagline ? `<p class="bbp-tagline">${escape(page.data.tagline)}</p>` : ''}</div>`,
    prose(page),
    projects.length ? `<section id="bbp-projects" aria-labelledby="bbp-projects-title"><h2 id="bbp-projects-title">Projects</h2>${cardGrid(projects)}</section>` : '',
  ].join('\n'));
}

/** @param {Page} page */
export function project(page) {
  const { data } = page;
  const buttons = page.links.map(({ label, href }, i) =>
    `<a class="bbp-button${i ? '' : ' bbp-button-main'}" href="${escape(href)}"><span>${escape(label)}</span></a>`).join('');
  return layout(page, `<article>
<div class="bbp-intro"><div class="bbp-title">${icon({ icon: page.icon, title: page.title, tint: data.tint })}<div>${h1(page)}${data.stage ? `<p>${escape(data.stage)}</p>` : ''}</div></div>
${data.tagline ? `<p class="bbp-tagline">${escape(data.tagline)}</p>` : ''}${buttons ? `<div class="bbp-buttons">${buttons}</div>` : ''}</div>
${prose(page)}
</article>${page.related.length ? `\n<section class="bbp-related" aria-labelledby="bbp-related-title"><h2 id="bbp-related-title">Related</h2>${cardGrid(page.related)}</section>` : ''}`);
}

const day = (page, date) => (date
  ? `<time datetime="${date}">${escape(new Intl.DateTimeFormat(page.site.config.lang ?? 'en-GB', { dateStyle: 'long', timeZone: 'UTC' }).format(new Date(date)))}</time>`
  : '');
const tags = (list) => (list?.length ? `<ul class="bbp-tags">${list.map((tag) => `<li>${escape(tag)}</li>`).join('')}</ul>` : '');

/** @param {Page} page */
const steps = (page) => (page.previous || page.next ? `<nav class="bbp-steps" aria-label="Previous and next">${
  [['prev', 'Previous', page.previous], ['next', 'Next', page.next]].map(([rel, label, to]) => (to
    ? `<a rel="${rel}" href="${escape(page.to(to.out))}"><small>${label}</small><span>${escape(to.title)}</span></a>` : '')).join('')
}</nav>` : '');

/** @param {Page} page */
export function post(page) {
  const { data } = page;
  return layout(page, `<article>
<div class="bbp-intro">${h1(page)}${data.description ? `<p class="bbp-tagline">${escape(data.description)}</p>` : ''}</div>
<div class="bbp-columns">
<div class="bbp-about">${day(page, data.date)}${tags(data.tags)}</div>
${prose(page)}
</div>
</article>
${steps(page)}`);
}

/** The list of posts. @param {Page} page */
export function blog(page) {
  const items = page.posts.map(({ href, title, date, description }) => `<li>${day(page, date) || '<span></span>'}<div><h2><a href="${escape(href)}">${escape(title)}</a></h2>${
    description ? `<p>${escape(description)}</p>` : ''}</div></li>`);
  return layout(page, `<div class="bbp-intro">${h1(page)}</div>
${prose(page)}
<ol class="bbp-posts">
${items.join('\n')}
</ol>`);
}

/** @param {Page} page @param {any} node */
function branch(page, node) {
  const title = node.menu ?? node.title;
  const link = node.page
    ? `<a href="${escape(page.to(node.page.out))}"${node.page.out === page.out ? ' aria-current="page"' : ''}>${escape(title)}</a>`
    : escape(title);
  if (!node.children.length) return `<li>${link}</li>`;
  return `<li><details${holds(node, page) ? ' open' : ''}><summary>${link}</summary><ul>${node.children.map((n) => branch(page, n)).join('')}</ul></details></li>`;
}
const holds = (node, page) => node.page?.out === page.out || node.children.some((child) => holds(child, page));

/** @param {Page} page */
export function wiki(page) {
  const { tree } = page;
  const contents = page.headings.filter(({ level }) => level === 2 || level === 3);
  const root = tree.page ? branch(page, { ...tree, children: [] }) : '';
  return layout(page, `<aside class="bbp-side">
<search class="bbp-search" data-index="${escape(page.to(page.site.searchIndex))}" hidden><input type="search" aria-label="Search" placeholder="Search" autocomplete="off" spellcheck="false"><div role="status"></div><ul></ul></search>
<details class="bbp-tree"><summary>Pages</summary><nav aria-label="Pages"><ul>${root}${tree.children.map((node) => branch(page, node)).join('')}</ul></nav></details>
</aside>
<article>
<div class="bbp-intro">${page.trail.length ? `<p class="bbp-trail">${page.trail.map(({ title, href }) => (href ? `<a href="${escape(href)}">${escape(title)}</a>` : `<span>${escape(title)}</span>`)).join('')}</p>` : ''}${h1(page)}</div>
${contents.length > 1 ? `<details class="bbp-contents"><summary>On this page</summary><nav aria-label="On this page"><ul>${
    contents.map(({ level, id, text }) => `<li${level === 3 ? ' class="bbp-sub"' : ''}><a href="#${escape(encodeURIComponent(id))}">${escape(text)}</a></li>`).join('')}</ul></nav></details>` : ''}
${prose(page)}
${page.linkedFrom.length ? `<section class="bbp-linked" aria-labelledby="bbp-linked-title"><h2 id="bbp-linked-title">Linked from</h2><ul>${
    page.linkedFrom.map((from) => `<li><a href="${escape(page.to(from.out))}">${escape(from.title)}</a></li>`).join('')}</ul></section>` : ''}
${steps(page)}
</article>`);
}

export const templates = { home, project, post, blog, wiki };
