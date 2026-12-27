// The parts that come with the package. A part gets the data of its block and
// the helpers of the page, and returns HTML.
import { escape } from './html.js';
import { card } from './templates.js';

const isMap = (v) => typeof v === 'object' && v !== null && !Array.isArray(v);

function only(item, allowed, where) {
  for (const key of Object.keys(item)) {
    if (!allowed.includes(key)) throw new Error(`unknown field "${key}" in ${where}; allowed: ${allowed.join(', ')}`);
  }
}

/** Pictures side by side, each with an optional second one for dark, and a caption. */
export function gallery(data, { image }) {
  if (!isMap(data) || !Array.isArray(data.pictures) || !data.pictures.length) {
    throw new Error('gallery needs "pictures", a list with "src" and "alt"');
  }
  only(data, ['pictures', 'caption'], 'gallery');
  const pictures = data.pictures.map((item) => {
    if (!isMap(item) || typeof item.src !== 'string' || typeof item.alt !== 'string') {
      throw new Error('every picture needs "src" and "alt"');
    }
    only(item, ['src', 'dark', 'alt'], 'a picture');
    const dark = item.dark ? `<source media="(prefers-color-scheme: dark)" srcset="${escape(image(item.dark))}">` : '';
    return `<div class="bbp-frame"><picture>${dark}<img src="${escape(image(item.src))}" alt="${escape(item.alt)}"></picture></div>`;
  });
  const caption = data.caption ? `<figcaption>${escape(data.caption)}</figcaption>` : '';
  return `<figure class="bbp-gallery" data-count="${Math.min(pictures.length, 3)}"><div>${pictures.join('')}</div>${caption}</figure>`;
}

/** Cards that link to other pages, or anywhere with a title and an address. */
export function cards(data, { find, link }) {
  if (!Array.isArray(data) || !data.length) throw new Error('cards needs a list of pages');
  const items = data.map((item) => {
    if (typeof item === 'string') return card(find(item));
    if (!isMap(item)) throw new Error('a card is the name of a page, or "page" or "link" with "title" and "text"');
    only(item, ['page', 'link', 'title', 'text', 'tint'], 'a card');
    if (typeof item.page === 'string') {
      const found = find(item.page);
      return card({ ...found, title: item.title ?? found.title, text: item.text ?? found.text, tint: item.tint ?? found.tint });
    }
    if (typeof item.link !== 'string' || typeof item.title !== 'string') throw new Error('a card needs "page", or "link" and "title"');
    return card({ href: link(item.link), title: item.title, text: item.text, tint: item.tint });
  });
  return `<div class="bbp-cards" data-count="${items.length}">${items.join('')}</div>`;
}
