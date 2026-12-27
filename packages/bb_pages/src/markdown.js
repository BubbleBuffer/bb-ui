// Markdown to HTML in two steps: `parsePage` finds the title, the headings and
// the text, and once every page is known `renderPage` resolves the links.
import MarkdownIt from 'markdown-it';
import { readYaml } from './fields.js';
import { escape } from './html.js';
import { findPage, resolveLink, resolveName } from './links.js';

const ALERTS = { NOTE: 'Note', TIP: 'Tip', IMPORTANT: 'Important', WARNING: 'Warning', CAUTION: 'Caution' };

/** @param {{html?: boolean}} config */
export function createMarkdown(config) {
  const md = MarkdownIt('commonmark', { html: config.html === true, maxNesting: 100 }).enable('table');
  // Every address goes through resolveLink, which names the file and the line.
  md.validateLink = () => true;
  md.inline.ruler.before('link', 'page_link', pageLink);
  Object.assign(md.renderer.rules, {
    fence: (tokens, i) => tokens[i].meta?.html ?? codeBlock(tokens[i].content, tokens[i].info),
    code_block: (tokens, i) => codeBlock(tokens[i].content, ''),
    table_open: () => '<div class="bbp-sheet bbp-table"><div class="bbp-scroll" tabindex="0" role="group" aria-label="Table"><table>\n',
    table_close: () => '</table></div></div>\n',
    alert_open: (tokens, i, options, _env, self) =>
      `${self.renderToken(tokens, i, options)}<p class="bbp-alert-title">${tokens[i].meta.label}</p>\n`,
    task_open: (tokens, i, options, _env, self) => self.renderToken(tokens, i, options)
      + (tokens[i].meta.done ? '<input type="checkbox" disabled checked aria-label="Done">' : '<input type="checkbox" disabled aria-label="Open">'),
  });
  return md;
}

/** `[[Page]]` and `[[Page|text]]` */
function pageLink(state, silent) {
  const match = /^\[\[([^[\]|\n]+)(?:\|([^[\]\n]+))?\]\]/.exec(state.src.slice(state.pos, state.posMax));
  if (!match) return false;
  if (!silent) {
    state.push('link_open', 'a', 1).meta = { name: match[1].trim() };
    state.push('text', '', 0).content = (match[2] ?? match[1]).trim();
    state.push('link_close', 'a', -1);
  }
  state.pos += match[0].length;
  return true;
}

function codeBlock(code, info) {
  const language = info.trim().split(/\s+/)[0];
  return `<div class="bbp-sheet bbp-code"><div class="bbp-code-bar"><span>${escape(language)}</span>`
    + '<button type="button" class="bbp-copy" hidden>Copy</button></div>'
    + `<pre class="bbp-scroll" tabindex="0"><code>${escape(code)}</code></pre></div>\n`;
}

const plain = (tokens) => (tokens ?? []).map((t) => {
  if (t.type === 'softbreak' || t.type === 'hardbreak') return ' ';
  if (t.type === 'image') return plain(t.children);
  return t.type === 'text' || t.type === 'code_inline' ? t.content : '';
}).join('');

/** The anchors GitHub gives to headings, so links to them work in both places. */
function slugger() {
  const used = new Map();
  return (text) => {
    const base = text.toLowerCase().trim().replace(/[^\p{L}\p{M}\p{N}\p{Pc}\- ]/gu, '').replace(/ /g, '-');
    let id = base;
    while (used.has(id)) {
      used.set(base, used.get(base) + 1);
      id = `${base}-${used.get(base)}`;
    }
    used.set(id, 0);
    return id;
  };
}

/** @param {any} md @param {any} page needs `body`; gets `tokens`, `heading`, `headings`, `ids` and `words` */
export function parsePage(md, page) {
  const tokens = md.parse(page.body, {});
  const slug = slugger();
  page.headings = [];
  page.ids = new Set();
  const words = [];
  let first = -1;
  tokens.forEach((token, i) => {
    if (token.type === 'heading_open') {
      const text = plain(tokens[i + 1].children).trim();
      const id = slug(text);
      token.attrSet('id', id);
      page.ids.add(id);
      if (token.tag === 'h1' && token.level === 0 && first < 0) first = i;
      else if (token.level === 0) page.headings.push({ level: Number(token.tag[1]), id, text });
    }
    if (token.type === 'inline' && i !== first + 1) words.push(plain(token.children));
    if (token.type === 'code_block' || (token.type === 'fence' && !partName(token))) words.push(token.content);
    if (token.type.startsWith('html') || token.children?.some((c) => c.type === 'html_inline')) {
      for (const [, id] of token.content.matchAll(/\s(?:id|name)="([^"]+)"/g)) page.ids.add(id);
    }
  });
  if (first >= 0) {
    const text = plain(tokens[first + 1].children).trim();
    // The template draws the title. A heading that says something else stays.
    if (page.data.title === undefined || page.data.title === text) {
      page.heading = { id: tokens[first].attrGet('id'), inline: tokens[first + 1] };
      page.title = text || undefined;
      tokens.splice(first, 3);
    } else {
      page.headings.unshift({ level: 2, id: tokens[first].attrGet('id'), text });
    }
  }
  page.tokens = tokens;
  page.words = words.join(' ').replace(/\s+/g, ' ').trim();
}

const partName = (token) => /^part(?:\s+(\S.*?))?\s*$/.exec(token.info);

/** Fills in `page.content` and `page.headingHtml`. @param {any} md @param {any} site @param {any} page */
export function renderPage(md, site, page) {
  if (page.heading) resolveInline(site, page, page.heading.inline, page.heading.inline.map[0] + 1);
  let line = 1;
  page.tokens.forEach((token, i) => {
    if (token.map) line = token.map[0] + 1;
    if (token.type === 'inline') {
      resolveInline(site, page, token, line);
      if (token.children.length === 1 && token.children[0].type === 'image') page.tokens[i - 1].attrSet('class', 'bbp-frame');
    }
    if (token.type === 'html_block') token.content = resolveHtml(site, page, token.content, line);
    if (token.type === 'blockquote_open') alert(page.tokens, i);
    if (token.type === 'list_item_open') task(page.tokens, i);
    if (token.type === 'fence' && partName(token)) token.meta = { html: renderPart(site, page, token, line) };
  });
  page.content = md.renderer.render(page.tokens, md.options, {});
  page.headingHtml = page.heading ? md.renderer.renderInline(page.heading.inline.children, md.options, {}) : escape(page.title);
  page.hasCode = page.tokens.some((t) => t.type === 'code_block' || (t.type === 'fence' && !t.meta));
}

function resolveInline(site, page, token, start) {
  let line = start;
  for (const child of token.children) {
    if (child.type === 'softbreak' || child.type === 'hardbreak') line += 1;
    if (child.type === 'link_open') {
      const found = child.meta?.name
        ? resolveName(site, page, child.meta.name, line)
        : resolveLink(site, page, child.attrGet('href'), { line });
      child.attrSet('href', found.href);
      note(page, found.page);
    }
    if (child.type === 'image') child.attrSet('src', resolveLink(site, page, child.attrGet('src'), { line, picture: true }).href);
    if (child.type === 'html_inline') child.content = resolveHtml(site, page, child.content, line);
  }
}

const note = (page, target) => {
  if (target && target !== page) target.linkedFrom.add(page);
};

/** The addresses in raw HTML, which is only there with `html: true`. */
function resolveHtml(site, page, html, line) {
  const resolve = (value, picture) => {
    const found = resolveLink(site, page, value.replaceAll('&amp;', '&'), { line, picture });
    note(page, found.page);
    return escape(found.href);
  };
  return html.replace(/(\s)(href|src|poster|srcset)="([^"]*)"/g, (all, space, name, value) => {
    if (!value) return all;
    if (name !== 'srcset') return `${space}${name}="${resolve(value, name !== 'href')}"`;
    const set = value.split(/,\s+/).map((item) => {
      const [url, ...size] = item.trim().split(/\s+/);
      return [resolve(url, true), ...size].join(' ');
    });
    return `${space}srcset="${set.join(', ')}"`;
  });
}

/** `> [!NOTE]` */
function alert(tokens, i) {
  const inline = tokens[i + 2];
  if (tokens[i + 1]?.type !== 'paragraph_open' || inline.children[0]?.type !== 'text') return;
  const kind = /^\[!(\w+)\]\s*$/.exec(inline.children[0].content)?.[1].toUpperCase();
  const after = inline.children[1]?.type;
  if (!Object.hasOwn(ALERTS, kind ?? '') || (after && after !== 'softbreak' && after !== 'hardbreak')) return;
  let depth = 0;
  const end = tokens.findIndex((t, at) => at >= i && (depth += t.type === 'blockquote_open' ? 1 : t.type === 'blockquote_close' ? -1 : 0) === 0);
  for (const at of [i, end]) tokens[at].tag = 'div';
  tokens[i].attrSet('class', `bbp-sheet bbp-alert bbp-alert-${kind.toLowerCase()}`);
  tokens[i].attrSet('role', 'note');
  // The label takes the place of the marker; the rest of the paragraph follows.
  inline.children.splice(0, 2);
  tokens[i + 1].hidden = !inline.children.length;
  tokens[i + 3].hidden = !inline.children.length;
  tokens[i].type = 'alert_open';
  tokens[i].meta = { label: ALERTS[kind] };
}

/** `- [ ] task` */
function task(tokens, i) {
  if (tokens[i + 1]?.type !== 'paragraph_open') return;
  const first = tokens[i + 2].children[0];
  const match = first?.type === 'text' && /^\[([ xX])\]\s+/.exec(first.content);
  if (!match) return;
  tokens[i].attrSet('class', 'bbp-task');
  first.content = first.content.slice(match[0].length);
  tokens[i].type = 'task_open';
  tokens[i].meta = { done: match[1] !== ' ' };
}

/** A fenced block ```` ```part name ```` */
function renderPart(site, page, token, line) {
  const fail = (at, message) => {
    site.fail(page.path, at, message);
    return '';
  };
  const name = partName(token)[1] ?? '';
  const known = Object.keys(site.parts);
  if (!Object.hasOwn(site.parts, name)) return fail(line, `unknown part "${name}"; there is: ${known.join(', ')}`);
  const { data, problem } = readYaml(token.content, line);
  if (problem) return fail(problem.line, problem.message);
  try {
    return String(site.parts[name](data, {
      page,
      escape,
      link(href) {
        const found = resolveLink(site, page, href, { line });
        note(page, found.page);
        return found.href;
      },
      image: (href) => resolveLink(site, page, href, { line, picture: true }).href,
      find(wanted) {
        const { page: target, problem: missing } = findPage(site, wanted);
        if (!target) throw new Error(missing);
        note(page, target);
        return site.cardOf(page, target);
      },
    }));
  } catch (e) {
    return fail(line, `part "${name}": ${e.message}`);
  }
}
