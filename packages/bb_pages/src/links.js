// Where links lead: to a page, to a file that is copied, to the repository or out.
import path from 'node:path/posix';
import { encodePath, relative } from './html.js';

const SCHEMES = new Set(['http:', 'https:', 'mailto:', 'tel:']);

/** The scheme as a browser reads it, which skips spaces and control characters. */
function schemeOf(url) {
  return /^([a-z][a-z0-9+.-]*:)/i.exec(url.replace(/[\u0000-\u0020\u007f-\u009f]/g, ''))?.[1].toLowerCase();
}

const decode = (text) => {
  try {
    return decodeURIComponent(text);
  } catch {
    return text;
  }
};

/**
 * Turns an address written in a content file into one for the finished page.
 * @param {any} site
 * @param {any} page the page the link is on
 * @param {string} href as written
 * @param {{line?: number, picture?: boolean, from?: string}} [where] `from`: the file it is written in
 * @returns {{href: string, page?: any}}
 */
export function resolveLink(site, page, href, { line, picture = false, from = page.path } = {}) {
  const what = picture ? 'picture' : 'link';
  const scheme = schemeOf(decode(href)) ?? schemeOf(href);
  if (scheme) {
    if (SCHEMES.has(scheme)) return { href: href.trim() };
    site.fail(from, line, `${scheme} addresses are not allowed; use ${[...SCHEMES].join(', ')} or a path`);
    return { href: '#' };
  }
  if (/^[\\/]{2}/.test(href)) return { href };

  const [, rawPath, query, hash] = /^([^?#]*)(\?[^#]*)?(?:#(.*))?$/s.exec(href);
  const broken = (why) => {
    site.broken(from, line, `${what} to "${decode(href)}": ${why}`);
    return { href };
  };
  const toPage = (target) => {
    const id = hash && decode(hash);
    if (id && !target.ids.has(id)) return broken(`${target === page ? 'this page' : target.path ?? target.out} has no heading "#${id}"`);
    const anchor = hash ? `#${encodeURIComponent(id)}` : '';
    if (target === page && !rawPath) return { href: anchor || '#', page: target };
    return { href: relative(page.out, target.out) + anchor, page: target };
  };
  if (!rawPath) return toPage(page);

  const written = decode(rawPath);
  const file = path.normalize(written.startsWith('/') ? written.slice(1) || '.' : path.join(path.dirname(from), written))
    .replace(/\/$/, '');
  if (file === '..' || file.startsWith('../')) return broken('it is outside the content folder');

  const target = site.byPath.get(file) ?? site.byOut.get(file) ?? site.byOut.get(path.join(file, 'index.html'));
  if (target) return toPage(target);
  if (site.unpublished.has(file)) return broken('that page is not published');
  const suffix = `${query ?? ''}${hash ? `#${hash}` : ''}`;
  const known = site.files?.has(file);
  if (!picture && site.config.source && (known || site.folders.has(file))) {
    return { href: `${site.config.source.replace(/\/+$/, '')}/${encodePath(file)}${suffix}` };
  }
  if (site.folders.has(file)) return broken('that folder has no page');
  if (!known && site.files) return broken('there is no such file');
  if (known) site.copies.set(file, file);
  return { href: relative(page.out, file) + suffix };
}

/** Finds a page by its title or file name, for `[[Page]]`, `related` and cards. */
export function findPage(site, name, pages = site.pages) {
  const wanted = name.trim().toLowerCase();
  const matches = [
    (page) => page.title.toLowerCase() === wanted,
    (page) => page.name.toLowerCase() === wanted,
    (page) => page.path && page.path.replace(/\.md$/i, '').toLowerCase() === wanted,
  ];
  for (const match of matches) {
    const found = pages.filter(match);
    if (found.length === 1) return { page: found[0] };
    if (found.length) return { problem: `"${name}" could be ${found.map((p) => p.path ?? p.out).join(' or ')}; use the path without .md` };
  }
  return { problem: `there is no page "${name}"` };
}

/** The URL of a `[[Page]]` link. */
export function resolveName(site, page, name, line) {
  // A page of the wiki comes before one elsewhere with the same name.
  const wiki = findPage(site, name, site.pages.filter((p) => p.template === 'wiki'));
  const found = wiki.page ? wiki : findPage(site, name);
  if (found.page) return { href: relative(page.out, found.page.out), page: found.page };
  site.broken(page.path, line, `link to [[${name}]]: ${found.problem}`);
  return { href: '#' };
}
