// Small helpers for writing HTML and for paths inside the site.
import path from 'node:path/posix';

const ENTITIES = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };

/** Escapes text for HTML, in elements and in quoted attributes. @param {unknown} value */
export const escape = (value) => String(value ?? '').replace(/[&<>"']/g, (c) => ENTITIES[c]);

/** A path as a URL: every part percent-encoded. @param {string} file */
export const encodePath = (file) => file.split('/').map(encodeURIComponent).join('/');

/** The relative URL from one file of the site to another. @param {string} from @param {string} to */
export function relative(from, to) {
  const rel = path.relative(path.dirname(from), to);
  return encodePath(rel) || './';
}

/** `agent-kit` becomes `Agent kit`. @param {string} name */
export function humanize(name) {
  const words = name.replace(/[-_\s]+/g, ' ').trim();
  return words.charAt(0).toUpperCase() + words.slice(1);
}

/** The absolute address of a page. @param {string} base @param {string} out */
export const absolute = (base, out) =>
  `${base.replace(/\/+$/, '')}/${encodePath(out).replace(/(^|\/)index\.html$/, '$1')}`;
